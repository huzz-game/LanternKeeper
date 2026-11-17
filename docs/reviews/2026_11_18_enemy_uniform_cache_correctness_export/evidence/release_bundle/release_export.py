"""Pinned clean release sources and bounded export. No benchmark or automatic engine run."""
from pathlib import Path, PurePosixPath
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
MANIFEST = json.loads((ROOT / "release_manifest.json").read_text(encoding="utf-8"))
TREE = json.loads((ROOT / "base_tree_manifest.json").read_text(encoding="utf-8"))


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def checked_file(root: Path, name: str) -> Path:
    relative = PurePosixPath(name)
    if relative.is_absolute() or ".." in relative.parts:
        raise ValueError(f"Unsafe source path: {name}")
    path = root.joinpath(*relative.parts)
    path.resolve().relative_to(root.resolve())
    return path


def project(side: str) -> Path:
    return ROOT / "clean_sources" / side


def check_bundle() -> None:
    assert digest(ROOT / "candidate.patch") == MANIFEST["patch_sha256"]
    assert digest(ROOT / "base_tree_manifest.json") == MANIFEST["base_tree_manifest_sha256"]
    assert digest(ROOT / "export_presets.cfg") == MANIFEST["preset_sha256"]
    target = MANIFEST["candidate_runtime_path"]
    for side in ("baseline", "candidate"):
        assert digest(ROOT / "runtime" / side / target) == MANIFEST[side + "_runtime_sha256"]


def verify(side: str) -> dict:
    root = project(side)
    for name, item in TREE.items():
        expected = item["sha256"]
        if side == "candidate" and name == MANIFEST["candidate_runtime_path"]:
            expected = MANIFEST["candidate_runtime_sha256"]
        assert digest(checked_file(root, name)) == expected, f"Unexpected source change: {side}/{name}"
    for name in MANIFEST["forbidden_additions"]:
        assert not (root / name).exists(), f"Verification overlay present: {name}"
    for name, expected in MANIFEST["unchanged_guardrails"].items():
        assert digest(root / name) == expected, name
    extras = []
    for path in root.rglob("*"):
        if not path.is_file():
            continue
        relative = path.relative_to(root)
        if relative.parts[0] == ".godot":
            continue
        if relative.as_posix() not in TREE:
            extras.append(relative.as_posix())
    assert not extras, f"Unreviewed source files: {extras}"
    return {"side": side, "files": len(TREE), "matched_pinned_source": True,
            "runtime_sha256": digest(root / MANIFEST["candidate_runtime_path"]),
            "original_runner_sha256": digest(root / ".agents/skills/godot/scripts/test/mini_test_runner.gd")}


def prepare() -> None:
    check_bundle()
    roots = [project(side) for side in ("baseline", "candidate")]
    if any(path.exists() for path in roots):
        raise RuntimeError("Refusing to replace existing clean sources; use verify to inspect them")
    actual_commit = subprocess.check_output(["git", "rev-parse", MANIFEST["base_commit"]],
                                            cwd=REPO, text=True).strip()
    assert actual_commit == MANIFEST["base_commit"]
    for root in roots:
        root.mkdir(parents=True)
    process = subprocess.Popen(["git", "cat-file", "--batch"], cwd=REPO,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    try:
        for index, (name, item) in enumerate(TREE.items(), 1):
            oid = item["git_blob"]
            process.stdin.write((oid + "\n").encode())
            process.stdin.flush()
            returned, kind, size = process.stdout.readline().decode().split()
            payload = process.stdout.read(int(size))
            assert returned == oid and kind == "blob" and process.stdout.read(1) == b"\n"
            assert hashlib.sha256(payload).hexdigest() == item["sha256"]
            for root in roots:
                output = checked_file(root, name)
                output.parent.mkdir(parents=True, exist_ok=True)
                output.write_bytes(payload)
            if index % 1000 == 0:
                print(f"Prepared {index}/{len(TREE)} pinned files for both sides", flush=True)
    finally:
        process.stdin.close()
        process.wait(timeout=30)
    assert process.returncode == 0
    directory = project("candidate").relative_to(REPO).as_posix()
    for check in (True, False):
        command = ["git", "apply"] + (["--check"] if check else [])
        subprocess.run(command + ["--directory=" + directory, str(ROOT / "candidate.patch")],
                       cwd=REPO, check=True)
    records = [verify(side) for side in ("baseline", "candidate")]
    (ROOT / "prepared_sources.json").write_text(json.dumps(records, indent=2), encoding="utf-8")
    print(json.dumps(records, indent=2))


def environment(side: str) -> dict:
    env = os.environ.copy()
    for key, leaf in [("TEMP", "temp"), ("TMP", "temp"), ("APPDATA", "appdata"),
                      ("LOCALAPPDATA", "localappdata")]:
        path = ROOT / "export_env" / side / leaf
        path.mkdir(parents=True, exist_ok=True)
        env[key] = str(path)
    env.update(PYTHONUTF8="1", PYTHONIOENCODING="utf-8")
    source = Path(MANIFEST["template"]["path"])
    assert digest(source) == MANIFEST["template"]["sha256"]
    destination = Path(env["APPDATA"]) / "Godot/export_templates" \
        / MANIFEST["template"]["version_directory"] / source.name
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, destination)
    assert digest(destination) == MANIFEST["template"]["sha256"]
    return env


def run_stage(command: list[str], side: str, name: str, env: dict, folder: Path) -> None:
    log = folder / (name + ".log")
    process = subprocess.Popen(command, cwd=project(side), env=env, stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW |
        subprocess.CREATE_NEW_PROCESS_GROUP)
    timed_out = False
    try:
        output, _ = process.communicate(timeout=180)
    except subprocess.TimeoutExpired:
        timed_out = True
        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                       capture_output=True, timeout=15)
        output, _ = process.communicate(timeout=15)
    log.write_bytes(output)
    lines = output.decode("utf-8", errors="replace").splitlines()
    diagnostics = [line for line in lines if re.search(r"SCRIPT ERROR:|Parse Error:|^ERROR:|^WARNING:", line)]
    record = {"command": command, "exit_code": process.returncode, "timeout": timed_out,
              "diagnostics": diagnostics, "pid": process.pid}
    (folder/(name+".json")).write_text(json.dumps(record, indent=2), encoding="utf-8")
    if timed_out or process.returncode != 0 or diagnostics:
        raise RuntimeError(f"{name} failed; preserve {log}, do not continue")


def export(side: str) -> None:
    check_bundle()
    source_record = verify(side)
    engine = Path(MANIFEST["engine"]["path"])
    assert digest(engine) == MANIFEST["engine"]["sha256"]
    output = ROOT / "artifacts" / side
    output.mkdir(parents=True, exist_ok=False)
    env = environment(side)
    common = [str(engine), "--headless", "--path", str(project(side))]
    run_stage(common + ["--import"], side, "import", env, output)
    verify(side)
    package = output / "original_package"
    package.mkdir()
    binary = package / "LanternKeeper.exe"
    run_stage(common + ["--export-release", MANIFEST["preset_name"], str(binary)],
              side, "export", env, output)
    verify(side)
    assert binary.is_file() and binary.stat().st_size > 0
    files = {p.relative_to(package).as_posix(): {"sha256": digest(p), "bytes": p.stat().st_size}
             for p in sorted(package.rglob("*")) if p.is_file()}
    assert all(Path(name).suffix.lower() in (".exe", ".dll") for name in files)
    archive = output / "LanternKeeper.zip"
    with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED) as stream:
        for name in files:
            stream.write(package / name, "LanternKeeper/" + name)
    with zipfile.ZipFile(archive) as stream:
        assert {i.filename: hashlib.sha256(stream.read(i)).hexdigest() for i in stream.infolist()} == {
            "LanternKeeper/" + name: item["sha256"] for name, item in files.items()}
    record = {"ok": True, "side": side, "source_commit": MANIFEST["base_commit"],
              "source": source_record, "preset_sha256": MANIFEST["preset_sha256"],
              "engine": MANIFEST["engine"], "template": MANIFEST["template"],
              "artifact_sha256": digest(binary), "bytes": binary.stat().st_size,
              "source_provenance": "Pinned base commit plus candidate runtime delta only",
              "base_tree_manifest_sha256": MANIFEST["base_tree_manifest_sha256"],
              "runtime_sha256": source_record["runtime_sha256"],
              "original_package": str(package), "package_files": files,
              "package_zip": str(archive), "zip_prefix": "LanternKeeper/",
              "package_zip_fingerprint": {"sha256": digest(archive), "bytes": archive.stat().st_size},
              "exe_fingerprint": files["LanternKeeper.exe"],
              "launch_performed": False, "performance_runs": 0}
    (output/"artifact_manifest.json").write_text(json.dumps(record, indent=2), encoding="utf-8")
    print(json.dumps(record, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["plan", "prepare", "verify", "export"])
    parser.add_argument("--side", choices=["baseline", "candidate"])
    args = parser.parse_args()
    if args.action in ("verify", "export") and args.side is None:
        parser.error("--side is required; export is always an explicit separate action")
    if args.action == "plan":
        check_bundle()
        print(json.dumps({"source": MANIFEST["base_commit"], "runtime_diff_allowlist":
            MANIFEST["runtime_diff_allowlist"], "preset": MANIFEST["preset_name"],
            "prepare_runs_engine": False, "export_runs_engine": True,
            "clean_sources_exist": {s: project(s).exists() for s in ("baseline", "candidate")},
            "commands": ["prepare", "verify --side baseline", "verify --side candidate",
                         "export --side baseline", "export --side candidate"],
            "benchmark_included": False}, indent=2))
    elif args.action == "prepare":
        prepare()
    elif args.action == "verify":
        check_bundle()
        print(json.dumps(verify(args.side), indent=2))
    elif args.action == "export":
        export(args.side)
