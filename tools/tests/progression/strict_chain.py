"""Strict fresh-save meadow chain. Offline by default; at most two attempts per batch.

Natural defeat, technical failure and interruption permanently stop this ledger.
Use --execute only in an assigned engine window, never alongside performance runs.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import subprocess
import tempfile
import time

import verify_progression as progression
from release_gate import (
    DENIED_PARTS, DENIED_SUFFIXES, ROOT_FILES, ROOT_RESOURCE_SUFFIXES, SOURCE_DIRS,
    import_changes, is_secret, isolated_environment, run_check, tree_manifest,
)

ROOT = Path(__file__).resolve().parents[3]
SCHEMA = "lantern_strict_earned_ten_v1"
TOOL_FILES = (
    "tools/tests/progression/strict_chain.py",
    "tools/tests/progression/verify_progression.py",
    "tools/tests/progression/progression_driver.gd",
    "tools/playtest_nights.py", "tools/playtest_nights.gd",
    "tools/playtest_observation.gd", "tools/release_gate.py",
)
LIMITS = {"run_external_seconds": 150, "driver_seconds": 140,
          "restart_seconds": 45, "batch_seconds": 540, "maximum_attempts_per_batch": 2}


def save(path: Path, value: dict) -> None:
    """Atomically persist the running marker before starting any gameplay process."""
    pending = path.with_name(path.name + ".tmp")
    pending.write_bytes((json.dumps(value, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))
    os.replace(pending, path)


def included(name: str) -> bool:
    path = PurePosixPath(name)
    if path.is_absolute() or ".." in path.parts:
        return False
    if len(path.parts) == 1:
        return name in ROOT_FILES or path.suffix.lower() in ROOT_RESOURCE_SUFFIXES
    if path.parts[0] not in SOURCE_DIRS:
        return False
    for index, part in enumerate(path.parts[:-1]):
        dispatcher_export = path.parts[:index] == (".agents", "skills", "godot", "scripts")
        if part.casefold() in DENIED_PARTS | {"evidence"} and not (
                dispatcher_export and part == "export"):
            return False
    return path.suffix.lower() not in DENIED_SUFFIXES and not is_secret(path.name)


def snapshot_commit(repository: Path, revision: str, destination: Path) -> tuple[str, dict]:
    """Read exact committed blobs, never an in-progress working tree or prior save."""
    commit = subprocess.check_output(
        ["git", "rev-parse", "--verify", revision + "^{commit}"], cwd=repository,
        text=True).strip()
    progression.require(not destination.exists(), "Snapshot destination already exists")
    destination.mkdir(parents=True)
    rows = subprocess.check_output(
        ["git", "ls-tree", "-rz", "--full-tree", commit], cwd=repository).split(b"\0")
    manifest = {}
    reader = subprocess.Popen(["git", "cat-file", "--batch"], cwd=repository,
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    try:
        for row in rows:
            if not row:
                continue
            meta, raw_name = row.split(b"\t", 1)
            mode, kind, oid = meta.decode().split()
            name = raw_name.decode("utf-8")
            if kind != "blob" or mode == "120000" or not included(name):
                continue
            reader.stdin.write(oid.encode() + b"\n")
            reader.stdin.flush()
            header = reader.stdout.readline().split()
            progression.require(len(header) == 3, "Cannot read committed blob")
            size = int(header[2])
            data = reader.stdout.read(size)
            progression.require(reader.stdout.read(1) == b"\n", "Truncated committed blob")
            object_bytes = b"blob " + str(size).encode() + b"\0" + data
            algorithm = hashlib.sha1 if len(oid) == 40 else hashlib.sha256
            progression.require(algorithm(object_bytes).hexdigest() == oid, "Blob hash mismatch")
            target = destination / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            manifest[name] = {"bytes": size, "sha256": hashlib.sha256(data).hexdigest()}
    finally:
        reader.stdin.close()
        reader.stdout.close()
        progression.require(reader.wait(timeout=10) == 0, "Git blob reader failed")
    progression.require(tree_manifest(destination) == manifest, "Snapshot copy mismatch")
    return commit, manifest


def check_tool_version(snapshot: Path) -> None:
    for name in TOOL_FILES:
        frozen = (snapshot / name).read_bytes().replace(b"\r\n", b"\n")
        local = (ROOT / name).read_bytes().replace(b"\r\n", b"\n")
        progression.require(frozen == local, "Controller/driver differs from frozen commit: " + name)


def require_ready(ledger: dict) -> None:
    progression.require(ledger.get("schema") == SCHEMA and ledger.get("mode") == "earned"
                        and ledger.get("target_depth") == 10, "Not a strict earned-ten ledger")
    progression.require(ledger.get("status") == "ready", "Stopped/interrupted/complete chain cannot resume")
    progression.require(ledger.get("limits") == LIMITS, "Chain timing policy changed")
    runs = ledger["runs"]
    progression.require(len(runs) < 10, "Chain has already reached ten attempts")
    for index, entry in enumerate(runs):
        progression.require(entry.get("index") == index and entry.get("depth") == index + 1
                            and entry.get("technical_ok") is True
                            and entry.get("victory") is True and entry.get("outcome") == "victory",
                            "History contains a gap, repeat, defeat or technical failure")
    expected = ledger.get("earned_profile")
    if not runs:
        progression.require(expected is None, "New chain cannot adopt an existing profile")
    else:
        progression.require(expected == runs[-1]["profile_after"], "Ledger profile continuity lost")
        progression.require(expected["runs"] == len(runs) and expected["wins"] == len(runs)
                            and expected["depths"]["meadow"] == len(runs) + 1,
                            "Next depth is not the preceding real victory's unlock")


def check_resume_files(ledger: dict, reports: Path, *, check_save: bool = True) -> None:
    snapshot = Path(ledger["snapshot"])
    expected = json.loads((reports / "source_manifest.json").read_text(encoding="utf-8"))
    progression.require(tree_manifest(snapshot) == expected, "Frozen source changed")
    check_tool_version(snapshot)
    if check_save and ledger["runs"]:
        previous = ledger["runs"][-1]
        profile = Path(previous["profile_path"])
        progression.require(hashlib.sha256(profile.read_bytes()).hexdigest()
                            == previous["profile_sha256"], "Save changed outside verified runs")


def execute_batch(ledger: dict, ledger_path: Path, godot: Path, attempts: int,
                  *, case_runner=None, source_checker=None, clock=time.monotonic) -> dict:
    """Exactly one natural attempt per depth; no recovery loop or replacement seed."""
    require_ready(ledger)
    progression.require(1 <= attempts <= 2, "Each batch permits one or two attempts")
    case_runner = case_runner or progression.run_case
    source_checker = source_checker or check_resume_files
    reports = ledger_path.parent
    deadline = clock() + LIMITS["batch_seconds"]
    ledger.pop("batch_stop", None)
    for _slot in range(min(attempts, 10 - len(ledger["runs"]))):
        require_ready(ledger)
        if deadline - clock() < LIMITS["run_external_seconds"] + LIMITS["restart_seconds"]:
            ledger["batch_stop"] = "insufficient_budget_for_full_run_and_restart"
            save(ledger_path, ledger)
            break
        index = len(ledger["runs"])
        entry = {"index": index, "depth": index + 1, "technical_ok": False, "victory": False}
        try:
            source_checker(ledger, reports)
            ledger["status"] = "running"
            ledger["in_flight_depth"] = index + 1
            save(ledger_path, ledger)
            entry = case_runner(godot, Path(ledger["snapshot"]), Path(ledger["workspace"]),
                                reports, "earned", index + 1, ledger["seed_base"] + index,
                                index, ledger["earned_profile"])
            source_checker(ledger, reports, check_save=False)
            progression.require(entry.get("index") == index and entry.get("depth") == index + 1,
                                "Runner returned a different attempt or depth")
        except Exception as error:
            entry.update(technical_ok=False, error=f"{type(error).__name__}: {error}")
        ledger["runs"].append(entry)
        ledger.pop("in_flight_depth", None)
        if entry.get("technical_ok") is not True:
            ledger["status"] = "stopped_technical"
        elif entry.get("victory") is not True or entry.get("outcome") != "victory":
            ledger["earned_profile"] = entry["profile_after"]
            ledger["status"] = "stopped_defeat"
        else:
            ledger["earned_profile"] = entry["profile_after"]
            ledger["status"] = "complete" if index == 9 else "ready"
        ledger["natural_victory_depths"] = [r["depth"] for r in ledger["runs"]
                                            if r.get("technical_ok") and r.get("victory")]
        ledger["chain_complete"] = ledger["status"] == "complete"
        save(ledger_path, ledger)
        print(json.dumps({"ledger": str(ledger_path), "depth": index + 1,
                          "status": ledger["status"], "victory": entry.get("victory", False)}),
              flush=True)
        if ledger["status"] != "ready":
            break
    return ledger


def create_chain(revision: str, seed: int, godot: Path) -> tuple[dict, Path]:
    tag = time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}"
    reports = ROOT / "build/strict_earned_chain" / tag
    reports.mkdir(parents=True)
    workspace = Path(tempfile.mkdtemp(prefix="lantern_strict_earned_"))
    snapshot = workspace / "source"
    ledger_path = reports / "ledger.json"
    ledger = {"schema": SCHEMA, "mode": "earned", "target_depth": 10,
              "status": "preparing", "runs": [], "earned_profile": None,
              "seed_base": seed, "workspace": str(workspace), "snapshot": str(snapshot),
              "limits": LIMITS, "chain_complete": False,
              "character_purchase": "花铃 (hua_ling), actual earned shards only; still play 阿萤 (ah_ying)",
              "input_policy": "Existing radius-105 circle/enemy-avoidance, offered upgrades and skills; no revives",
              "scope": "Natural earned progression, headless fixed-60; not rendered performance",
              "snapshot_exclusions": "Builds/caches/source packs/reviews/evidence/secrets; runtime bytes come directly from commit"}
    save(ledger_path, ledger)
    try:
        commit, original = snapshot_commit(ROOT, revision, snapshot)
        ledger["source_commit"] = commit
        ledger["input_fingerprint"] = progression.fingerprint(original)
        save(reports / "input_manifest.json", original)
        check_tool_version(snapshot)
        env = isolated_environment(workspace / "import_user", godot)
        run_check("import", [str(godot), "--headless", "--path", str(snapshot), "--import"],
                  env, snapshot, reports, timeout=120, structured=False)
        run_check("driver_parse", [str(godot), "--headless", "--path", str(snapshot),
                  "--script", "res://" + progression.DRIVER, "--check-only"],
                  env, snapshot, reports, timeout=30, structured=False)
        imported = tree_manifest(snapshot)
        ledger["import_changes"] = import_changes(original, imported)
        save(reports / "source_manifest.json", imported)
        ledger["status"] = "ready"
    except Exception as error:
        ledger.update(status="stopped_technical", error=f"{type(error).__name__}: {error}")
    save(ledger_path, ledger)
    return ledger, ledger_path


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--commit", help="Explicit approved production commit, including this tool")
    source.add_argument("--resume", type=Path, help="This strict chain's own ready ledger only")
    parser.add_argument("--runs", type=int, choices=(1, 2), default=2)
    parser.add_argument("--seed", type=int, default=1117)
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args(argv)
    progression.require(1 <= args.seed <= 2147483000, "Invalid seed")
    if not args.execute:
        print(json.dumps({"status": "offline_plan_only", "engine_started": False,
                          "runs": args.runs, "source_commit": args.commit,
                          "resume": str(args.resume) if args.resume else None, "limits": LIMITS,
                          "stop_on": ["natural defeat", "technical failure", "interruption"],
                          "requires": "Explicit engine window, final frozen revision, and --execute"}))
        return 0
    godot = Path(os.environ.get("GODOT_BIN", ""))
    progression.require(godot.is_file(), "Set GODOT_BIN to the explicit engine executable")
    progression.require(not any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")),
                        "Portable Godot bypasses isolated user data")
    if args.resume:
        path = args.resume.resolve()
        ledger = json.loads(path.read_text(encoding="utf-8"))
        require_ready(ledger)
    else:
        ledger, path = create_chain(args.commit, args.seed, godot)
    if ledger["status"] == "ready":
        execute_batch(ledger, path, godot, args.runs)
    print(json.dumps({"ledger": str(path), "status": ledger["status"],
                      "chain_complete": ledger["chain_complete"]}), flush=True)
    return 0 if ledger["status"] in ("ready", "complete") else 1


if __name__ == "__main__":
    raise SystemExit(main())
