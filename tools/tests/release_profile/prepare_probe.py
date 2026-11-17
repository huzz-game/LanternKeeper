"""Offline-only original-release probe preparation and evidence validation.

This module never launches a process. An assigned engine window and a separate
bounded runner are required for the prepared argv; preparation is not a pilot.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import uuid

HERE = Path(__file__).resolve().parent
CASES = ("normal_new_game", "stress_180_fixture")
AUTOLOADS = {"EventBus", "Settings", "SaveService", "GameState", "PlatformServices",
             "AudioManager", "NightProfile"}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def manifest(root: Path) -> dict[str, str]:
    paths = list(root.rglob("*"))
    require(not any(p.is_symlink() for p in paths), "Package contains symbolic links")
    return {p.relative_to(root).as_posix(): sha(p) for p in paths if p.is_file()}


def write_json(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def settings_diff(before: dict, after: dict, main_scene: str) -> dict:
    require(bool(before) and bool(after), "Missing complete settings comparison")
    changed = {key: {"before": before.get(key), "after": after.get(key)}
               for key in sorted(before.keys() | after.keys())
               if before.get(key) != after.get(key)}
    require(set(changed) == {"application/run/main_scene"},
            "Unexpected settings differences (only main_scene is permitted)")
    require(after["application/run/main_scene"] == json.dumps(main_scene, ensure_ascii=False),
            "Effective diagnostic main scene differs from prepared absolute path")
    return changed


def validate_contract(contract: dict, exe_sha: str) -> None:
    require(contract.get("exe_sha256") == exe_sha, "Contract is for a different EXE")
    require(bool(re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}",
                              contract.get("source_commit", ""))), "Require frozen source commit")
    require(contract.get("resource_coverage") == "all_exported_production_entries",
            "Require all exported production entries, including remapped binaries")
    resources = contract.get("runtime_resource_sha256", {})
    require(bool(resources), "Missing exported PCK resource manifest")
    for path, digest in resources.items():
        require(path.startswith("res://") and ".." not in path.split("/"),
                "Resource path must stay in the embedded PCK")
        require(bool(re.fullmatch(r"[0-9a-f]{64}", digest)), "Invalid resource SHA-256")
    require(bool(contract.get("settings")) and bool(contract.get("effective_settings")),
            "Missing complete raw/effective settings baseline")
    require(bool(contract.get("baseline_provenance")) and bool(contract.get("resource_provenance")),
            "Missing independently verified settings/export mapping provenance")
    for key in ("settings", "effective_settings"):
        require(contract[key].get("application/config/disable_project_settings_override", "false")
                == "false", "Project disables overrides")
        require(contract[key].get("application/config/project_settings_override", '""') == '""',
                "Later custom override file prevents a single-setting comparison")
    require(isinstance(contract.get("stress_pool"), dict), "Missing frozen pool contract")


def prepare(package: Path, exe_relative: str, workspace: Path, contract: dict,
            case: str, *, formal: bool = False) -> dict:
    package, workspace = package.resolve(), workspace.resolve()
    require(package.is_dir(), "Missing original extracted delivery package")
    require(case in CASES, "Unknown measurement case")
    require(not workspace.exists(), "Require a new isolated workspace")
    require(not workspace.is_relative_to(package) and not package.is_relative_to(workspace),
            "Workspace and delivery package must be disjoint")
    executable = (package / exe_relative).resolve()
    require(executable.is_relative_to(package) and executable.is_file(), "Invalid package EXE")
    require(executable.suffix.lower() == ".exe", "Expected Windows exported executable")
    before = manifest(package)
    require(not any(Path(name).name.casefold() in
                    {"override.cfg", "project.godot", "_sc_", "._sc_"} for name in before),
            "Original package contains override, loose project or portable mode markers")
    validate_contract(contract, sha(executable))
    workspace.mkdir(parents=True)
    copied = workspace / "package"
    shutil.copytree(package, copied)
    require(manifest(copied) == before, "Copied package differs from original")
    require(manifest(package) == before, "Original package changed during copy")
    probe = workspace / "probe"
    probe.mkdir()
    shutil.copyfile(HERE / "release_profile.gd", probe / "release_profile.gd")
    # The full scene is preauthored; only its script reference becomes absolute.
    scene = (HERE / "release_profile.tscn").read_text(encoding="utf-8")
    require(scene.count('path="release_profile.gd"') == 1, "Unexpected entry scene template")
    scene = scene.replace('path="release_profile.gd"',
                          "path=" + json.dumps((probe / "release_profile.gd").as_posix()))
    (probe / "release_profile.tscn").write_text(scene, encoding="utf-8")
    main_scene = (probe / "release_profile.tscn").as_posix()
    copied_exe = copied / executable.relative_to(package)
    override = copied_exe.parent / "override.cfg"
    override.write_text('[application]\nrun/main_scene=' + json.dumps(main_scene) + '\n',
                        encoding="utf-8")
    output = workspace / "output"
    output.mkdir()
    user_root = workspace / "user"
    user_root.mkdir()
    options = {"nonce": uuid.uuid4().hex, "case": case, "seed": 1117,
               "source_commit": contract["source_commit"], "exe_sha256": sha(copied_exe),
               "runtime_resource_sha256": contract["runtime_resource_sha256"],
               "warmup_seconds": 10.0 if formal else 2.0,
               "sample_seconds": 20.0 if formal else 5.0,
               "report_path": (output / "report.json").as_posix(),
               "screenshot_path": (output / "frame.png").as_posix()}
    argv = [str(copied_exe), "--resolution", "1280x720", "--rendering-method",
            "gl_compatibility", "--rendering-driver", "opengl3_angle", "--audio-driver",
            "Dummy", "--disable-vsync", "--max-fps", "0", "--log-file",
            str(output / "engine.log"), "--", json.dumps(options, ensure_ascii=False)]
    request = {"engine_started": False, "runtime_validated": False,
               "mode": "formal" if formal else "pilot", "case": case,
               "timeout_seconds": 60 if formal else 30,
               "argv": argv, "cwd": str(copied_exe.parent), "user_root": str(user_root),
               "package": str(copied), "original_package": str(package),
               "package_manifest": before, "prepared_manifest": manifest(copied),
               "probe_manifest": manifest(probe), "probe": str(probe),
               "main_scene": main_scene, "options": options, "contract": contract,
               "required_runner": "Use isolated_environment with this user_root; collect process "
               "exit code, complete logs, elapsed wall time and normal shutdown; no retry."}
    write_json(workspace / "request.json", request)
    return request


def validate_evidence(request: dict, report: dict, logs: str, *, exit_code: int,
                      elapsed_seconds: float) -> dict:
    """Fail closed. Process exit/shutdown still requires external runner evidence."""
    require(exit_code == 0 and 0 < elapsed_seconds <= request["timeout_seconds"],
            "Process failed or exceeded its unchanged external limit")
    for marker in ("RELEASE_PROFILE_STARTED ", "RELEASE_PROFILE_RESULT ",
                   "RELEASE_PROFILE_SHUTDOWN "):
        lines = [line.split(marker, 1)[1] for line in logs.splitlines() if marker in line]
        require(len(lines) == 1, "Missing or repeated nonce marker: " + marker)
        payload = json.loads(lines[0])
        require(payload.get("nonce") == request["options"]["nonce"]
                and payload.get("case") == request["case"], "Stale or mismatched marker")
        if marker != "RELEASE_PROFILE_STARTED ":
            require(payload.get("ok") is True, "Probe terminal marker failed")
    require(not re.search(r"SCRIPT ERROR|(?:^|\n)\s*(?:ERROR|WARNING):", logs),
            "Engine diagnostics present")
    require(report.get("ok") is True and not report.get("failures"), "Probe reported failure")
    require(report.get("nonce") == request["options"]["nonce"]
            and report.get("case") == request["case"], "Stale or wrong report")
    require(report.get("seed") == request["options"]["seed"]
            and report.get("artificial_fixture") is (request["case"] == "stress_180_fixture"),
            "Seed or fixture provenance differs")
    require(report.get("debug_build") is False and report.get("editor_feature") is False,
            "Not an exported release")
    require(report.get("build_context") == "release_original_exe_external_override",
            "Wrong diagnostic provenance")
    require(report.get("source_commit") == request["contract"]["source_commit"],
            "Wrong frozen source commit")
    require(report.get("sample_frames", 0) >= 120 and report.get("resolution") == [1280, 720],
            "Insufficient real frames or incorrect resolution")
    require(report.get("renderer") == "gl_compatibility"
            and report.get("draw_calls", {}).get("mean", 0) > 0, "No actual intended rendering")
    require(report.get("vsync") == 0 and report.get("max_fps") == 0
            and report.get("audio_driver") == "Dummy", "Sampling controls differ")
    require(report.get("end_run_state", {}).get("page") == "hud",
            "Probe left actual gameplay")
    raw = report.get("raw", {})
    require(all(len(raw.get(key, [])) == report["sample_frames"] for key in
                ("frame_ms", "draw_calls", "objects", "render_cpu_ms", "render_gpu_ms", "probe_ms")),
            "Raw sample counts differ")
    require(all(math.isfinite(value) and value > 0 for value in raw["frame_ms"]),
            "Invalid wall-frame interval")
    for key in ("warmup_requested_seconds", "sample_requested_seconds"):
        option = key.replace("_requested", "")
        require(report.get(key) == request["options"][option], "Sampling protocol changed")
    require(report.get("sample_actual_seconds", 0) >= request["options"]["sample_seconds"],
            "Sampling ended early")
    require(report.get("warmup_actual_seconds", 0) >= request["options"]["warmup_seconds"],
            "Warmup ended early")
    integrity = report["integrity"]
    contract = request["contract"]
    require(integrity["exe_sha256"] == contract["exe_sha256"], "Wrong running executable")
    require(Path(integrity["exe_path"]).resolve() == Path(request["argv"][0]).resolve(),
            "Unexpected executable path")
    require(Path(integrity["user_data_dir"]).resolve().is_relative_to(Path(request["user_root"])),
            "User data escaped isolation")
    require(integrity["runtime_resource_sha256"] == contract["runtime_resource_sha256"],
            "Actual PCK resources differ")
    require(integrity["entry_scene"] == request["main_scene"]
            and integrity["current_scene"] == request["main_scene"], "Wrong entry scene")
    for name in AUTOLOADS:
        require(integrity["autoloads"].get("autoload/" + name) is True, "Missing real autoload")
    profile = integrity["initial_profile"]
    require(all(profile.get(key, 0) == 0 for key in
                ("runs", "wins", "stardust", "shards", "total_loops", "best_bloom"))
            and profile.get("unlocked") == ["ah_ying"]
            and profile.get("depths") == {"meadow": 1, "crystal": 1}
            and not profile.get("discoveries")
            and all(value == 0 for value in profile.get("buildings", {}).values()),
            "Initial profile contains earned/injected progress")
    differences = {key: settings_diff(contract[key], integrity[key], request["main_scene"])
                   for key in ("settings", "effective_settings")}
    if request["case"] == "stress_180_fixture":
        require(report.get("initial_pool") == contract["stress_pool"], "Initial pool differs")
        require(bool(report.get("population_samples_4hz")), "No stress population samples")
        for sample in report["population_samples_4hz"]:
            require(sample["active_enemies"] == 180 and sample["pool"] == contract["stress_pool"],
                    "Stress pool population/order drift")
    for root, expected in ((request["package"], request["prepared_manifest"]),
                           (request["original_package"], request["package_manifest"]),
                           (request["probe"], request["probe_manifest"])):
        require(manifest(Path(root)) == expected, "Package or harness changed during run")
    screenshot = Path(request["options"]["screenshot_path"])
    data = screenshot.read_bytes()
    require(data[:8] == b"\x89PNG\r\n\x1a\n"
            and int.from_bytes(data[16:20], "big") == 1280
            and int.from_bytes(data[20:24], "big") == 720, "Missing actual 1280x720 PNG")
    return {"ok": True, "settings_diff": differences, "nonce": request["options"]["nonce"],
            "visual_review_pending": True, "mode": request["mode"]}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", required=True, type=Path)
    parser.add_argument("--exe", required=True)
    parser.add_argument("--workspace", required=True, type=Path)
    parser.add_argument("--contract", required=True, type=Path)
    parser.add_argument("--case", choices=CASES, required=True)
    args = parser.parse_args()
    request = prepare(args.package, args.exe, args.workspace,
                      json.loads(args.contract.read_text(encoding="utf-8")), args.case)
    print(json.dumps({"request": str(args.workspace / "request.json"),
                      "engine_started": False, "timeout_seconds": request["timeout_seconds"]}))


if __name__ == "__main__":
    main()
