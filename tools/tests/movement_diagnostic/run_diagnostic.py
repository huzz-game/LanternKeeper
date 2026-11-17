"""Independent, fail-stop diagnostic scheduler. Default/status/prepare never run Godot.

Engine actions require an assigned window and an explicit --preflight-next or
--measurement-next invocation. Each invocation executes exactly one frozen stage.
No retries, production optimizations, exports, or extra performance samples.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import sys
import uuid

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
PREPARED = ROOT / "build/movement_diagnostic_a8857ac"
SOURCE = "a8857ac897db20b95ee9377b074e51b1d50cb4ab"
ENGINE_SHA = "c8f0a6bc45a19b33541501e57f6f7cd972ab18453743266339d495cbbe846643"
ENGINE = Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
RUNTIME_ENGINE = ENGINE.with_name("Godot_v4.7.2-stable_win64.exe")
RUNTIME_SHA = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
VARIANTS = ("baseline", "count_only", "timed")
ORDER = ("baseline", "count_only", "timed", "count_only", "timed", "baseline",
         "timed", "baseline", "count_only")
SHORT = dict(zip(VARIANTS, ("b", "c", "t")))
AUTOLOADS = ("EventBus", "Settings", "SaveService", "GameState", "PlatformServices",
             "AudioManager", "NightProfile")
STEPS = [0, 120, 360, 600]
POOL = {"resident_enemies": 184, "active_indices": list(range(183, 3, -1)),
        "first_pool_index": 0, "first_active_index": 183}
BOOT = "res://diagnostic/bootstrap.tscn"
OBSERVER = "res://diagnostic/diagnostic_profile.tscn"
OVERLAYS = ("bootstrap.gd", "bootstrap.gd.uid", "bootstrap.tscn",
            "behavior_driver.gd", "behavior_driver.gd.uid")
PROTOCOL = "movement_diagnostic_offline_v2"


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def write(path: Path, value: dict) -> None:
    # Atomic state replacement; no directory removal or cleanup of evidence.
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, indent=2, ensure_ascii=False, allow_nan=False) + "\n",
                         encoding="utf-8")
    temporary.replace(path)


def module(path: Path, name: str):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


def stages() -> list[dict]:
    result = [{"kind": "import", "variant": v, "timeout": 180} for v in VARIANTS]
    result += [{"kind": "parse", "variant": v, "timeout": 60} for v in VARIANTS]
    # Baseline repeat detects fixture/render nondeterminism; these are NOT timing samples.
    for size in ([1280, 720], [1920, 1080]):
        result += [{"kind": "behavior", "variant": v, "size": size, "timeout": 90}
                   for v in ("baseline", "baseline", "count_only", "timed")]
    result.append({"kind": "compare", "timeout": 0})
    return result


def path_precheck(root: Path) -> dict:
    # Observed pinned 4.7.2 GLES3 layout, plus longer shader-class safety envelope.
    # MAX_PATH directories can fail before a 260-char file; use strict 240 limit.
    suffix = Path("Godot/app_userdata/Lantern Keeper/shader_cache")
    candidates = []
    for base in (root / "r99/a", root / "r99/l", root / "p/t/.godot"):
        candidates += [base / suffix / shader / ("f" * 64) / ("f" * 40 + ".cache")
                       for shader in ("CanvasShaderGLES3", "S" * 48)]
    rows = [{"file": str(p), "file_chars": len(str(p)),
             "directory_chars": len(str(p.parent))} for p in candidates]
    require(max(r["directory_chars"] for r in rows) < 240
            and max(r["file_chars"] for r in rows) < 240,
            "Shader hash directory/file exceeds conservative 240-character budget")
    return {"ok": True, "limit_exclusive": 240, "paths": rows,
            "basis": "Observed CanvasShaderGLES3 / 64-hex directory / 40-hex.cache; "
                     "also test 48-character shader class envelope; no long-path assumption"}


def inventory(project: Path) -> dict[str, str]:
    result = {}
    for path in project.rglob("*"):
        require(not path.is_symlink() and not path.is_junction(), "Linked project/cache forbidden")
        if path.is_file() and ".godot" not in path.relative_to(project).parts:
            result[path.relative_to(project).as_posix()] = sha(path)
    return result


def override(scene: str) -> bytes:
    return ('[application]\nrun/main_scene=' + json.dumps(scene) + '\n').encode("utf-8")


def validate_generated_import(path: Path, name: str, expected: dict, templates: dict) -> None:
    require(name in templates, "Unknown generated import: " + name)
    template = templates[name]
    png = name.removesuffix(".import")
    require(name not in expected and expected.get(png) == template["png_sha256"],
            "Import template does not match frozen PNG: " + name)
    data = path.read_bytes()
    require(('source_file="' + template["source_file"] + '"\n').encode() in data,
            "Wrong import source_file: " + name)
    normalized, count = re.subn(rb'^uid="uid://[a-z0-9]+"$', b'uid="<generated>"', data, flags=re.M)
    require(count == 1 and hashlib.sha256(normalized).hexdigest() == template["normalized_import_sha256"],
            "Import path/parameters differ from reviewed metadata: " + name)


def reuse_imports(root: Path, source_root: Path, projects: dict) -> dict:
    """Copy (never share) validated imports; old failed workspace remains untouched."""
    source_root = source_root.resolve()
    require(source_root != root and not source_root.is_symlink() and not source_root.is_junction(),
            "Reuse requires a distinct physical workspace")
    old_spec, old_state = read(source_root / "spec.json"), read(source_root / "state.json")
    require(old_spec["source_commit"] == SOURCE and old_spec["root"] == str(source_root)
            and sha(source_root / "spec.json") == old_state["spec_sha256"], "Untrusted cache source")
    require(old_state["measurement_done"] == 0, "Only preflight import caches may be reused")
    require(all(any(row["stage"] == {"kind": "import", "variant": v, "timeout": 180}
                    for row in old_state["completed"]) for v in VARIANTS), "Missing validated imports")
    for row in old_state["completed"]:
        for name, digest in row["files"].items():
            require(sha(source_root / row["directory"] / name) == digest, "Changed old import evidence")
    cache_hashes = {}
    sidecars = old_state["import_sidecars"]
    for variant in VARIANTS:
        old_project = source_root / "p" / SHORT[variant]
        new_project = root / "p" / SHORT[variant]
        old_files = inventory(old_project)
        require(set(old_files) == set(old_spec["projects"][variant]) | set(sidecars[variant]),
                "Unknown old source file")
        for name, digest in old_spec["projects"][variant].items():
            require(old_files[name] == digest, "Old pinned source changed: " + name)
            if name != "diagnostic/bootstrap.gd":
                require(projects[variant].get(name) == digest,
                        "Production/instrumentation source differs for cache reuse: " + name)
                previous = (old_project / name).stat()
                os.utime(new_project / name, ns=(previous.st_atime_ns, previous.st_mtime_ns))
        for name, digest in sidecars[variant].items():
            require(old_files[name] == digest, "Old imported sidecar changed")
            shutil.copy2(old_project / name, new_project / name)
        cache = old_project / ".godot"
        require(cache.is_dir() and not cache.is_junction() and not cache.is_symlink(), "Missing real cache")
        files = list(cache.rglob("*"))
        require(not any(p.is_symlink() or p.is_junction() for p in files), "Linked cache forbidden")
        cache_hashes[variant] = {p.relative_to(cache).as_posix(): sha(p) for p in files if p.is_file()}
        shutil.copytree(cache, new_project / ".godot")
        for name, digest in cache_hashes[variant].items():
            require(sha(new_project / ".godot" / name) == digest, "Cache copy changed bytes")
    return {"source_root": str(source_root), "source_spec_sha256": sha(source_root / "spec.json"),
            "cache_initial_sha256": cache_hashes, "locked_sidecars": sidecars,
            "allowed_helper_change": "diagnostic/bootstrap.gd", "shared_writable_cache": False}


def prepare(root: Path, import_source: Path | None = None) -> dict:
    root = root.resolve()
    require(not root.exists(), "Use a new short root; never overwrite or reuse an earlier batch")
    visual = module(ROOT / "tools/visual_compare.py", "movement_visual_dependency_check")
    path_report = path_precheck(root)
    require(ENGINE.is_file() and sha(ENGINE) == ENGINE_SHA, "Pinned engine bytes differ")
    require(RUNTIME_ENGINE.is_file() and sha(RUNTIME_ENGINE) == RUNTIME_SHA,
            "Pinned actual engine bytes differ")
    plan = read(PREPARED / "run_plan.json")
    require(plan["source_commit"] == SOURCE, "Prepared base differs")
    require(tuple(row["variant"] for row in plan["measurement"]) == ORDER, "Nine-run order differs")
    root.mkdir(parents=True)
    write(root / "owner.json", {"protocol": PROTOCOL, "source_commit": SOURCE,
                               "root": str(root), "engine_started": False})
    write(root / "path_precheck.json", path_report)
    pins = {str(Path(sys.executable).resolve()): sha(Path(sys.executable))}
    for path in [HERE / "run_diagnostic.py", *(HERE / n for n in OVERLAYS),
                 HERE / "expected_generated_imports.json",
                 ROOT / "tools/release_gate.py", ROOT / "tools/visual_compare.py",
                 PREPARED / "run_plan.json", PREPARED / "measurement_contract.json",
                 PREPARED / "observer/diagnostic_profile.gd",
                 PREPARED / "observer/diagnostic_profile.tscn"]:
        pins[str(path.resolve())] = sha(path)
    projects = {}
    for variant in VARIANTS:
        source = PREPARED / "projects" / variant
        expected = read(PREPARED / (variant + "_manifest.json"))
        pins[str((PREPARED / (variant + "_manifest.json")).resolve())] = sha(
            PREPARED / (variant + "_manifest.json"))
        destination = root / "p" / SHORT[variant]
        destination.mkdir(parents=True)
        for name, entry in expected.items():
            rel = PurePosixPath(name)
            require(not rel.is_absolute() and ".." not in rel.parts and ":" not in name,
                    "Unsafe prepared manifest path")
            # Copy runtime and existing fixtures, not unrelated docs or full-repo tool snapshots.
            utilities = {".agents/skills/godot/scripts/utils/uid_utils.gd",
                         ".agents/skills/godot/scripts/utils/uid_utils.gd.uid"}
            if rel.parts[0] in {".agents", "docs", "tools"} and name not in utilities:
                continue
            original = source / name
            require(sha(original) == entry["sha256"], "Prepared source changed: " + name)
            target = destination / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(original, target)
        overlay = destination / "diagnostic"
        overlay.mkdir()
        for name in OVERLAYS:
            shutil.copyfile(HERE / name, overlay / name)
        for name in ("diagnostic_profile.gd", "diagnostic_profile.tscn"):
            shutil.copyfile(PREPARED / "observer" / name, overlay / name)
        (destination / "override.cfg").write_bytes(override(BOOT))
        projects[variant] = inventory(destination)
    spec = {"protocol": PROTOCOL, "source_commit": SOURCE, "engine": str(ENGINE),
            "engine_sha256": ENGINE_SHA, "runtime_engine": str(RUNTIME_ENGINE),
            "runtime_sha256": RUNTIME_SHA, "pins": pins, "projects": projects,
            "preflight": stages(), "measurement_order": ORDER, "root": str(root),
            "python": str(Path(sys.executable).resolve()),
            "numpy": visual.np.__version__, "pillow": visual.pillow_version,
            "generated_imports": read(HERE / "expected_generated_imports.json")}
    reused = reuse_imports(root, import_source, projects) if import_source else {}
    spec["import_cache_provenance"] = reused
    write(root / "spec.json", spec)
    write(root / "state.json", {"spec_sha256": sha(root / "spec.json"), "status": "ready",
                               "preflight_done": 0, "measurement_done": 0, "completed": [],
                               "import_sidecars": reused.get("locked_sidecars", {})})
    return {"prepared": str(root), "engine_started": False, "preflight_stages": len(stages()),
            "measurement_samples": 9, "status": "awaiting_assigned_engine_window"}


def verify(root: Path, spec: dict, state: dict) -> None:
    require(read(root / "owner.json")["protocol"] == PROTOCOL, "Wrong workspace owner")
    require(spec["root"] == str(root.resolve()), "Batch moved; paths are pinned")
    require(sha(root / "spec.json") == state["spec_sha256"], "Frozen spec changed")
    require(str(Path(sys.executable).resolve()) == spec["python"], "Use the pinned visual Python")
    visual = module(ROOT / "tools/visual_compare.py", "movement_visual_dependency_check")
    require(visual.np.__version__ == spec["numpy"] and visual.pillow_version == spec["pillow"],
            "Visual dependency version changed")
    require(spec["preflight"] == stages() and tuple(spec["measurement_order"]) == ORDER,
            "Schedule changed")
    require(sha(ENGINE) == ENGINE_SHA, "Engine changed")
    require(sha(RUNTIME_ENGINE) == RUNTIME_SHA and spec["runtime_sha256"] == RUNTIME_SHA
            and spec["runtime_engine"] == str(RUNTIME_ENGINE), "Actual engine changed")
    path_precheck(root)
    for name, digest in spec["pins"].items():
        require(sha(Path(name)) == digest, "Pinned tool/observer changed: " + name)
    for variant, expected in spec["projects"].items():
        project = root / "p" / SHORT[variant]
        actual = inventory(project)
        require((project / "override.cfg").read_bytes() in (override(BOOT), override(OBSERVER)),
                "Unreviewed main-scene override")
        # Only missing sidecars of exact pinned scripts may be created by import.
        # Pin the resulting bytes after that variant's first import.
        generated = {name + ".uid" for name in expected
                     if name.endswith(".gd") and name + ".uid" not in expected}
        for name in set(actual) - set(expected):
            if name.endswith(".png.import"):
                validate_generated_import(project / name, name, expected,
                                          spec["generated_imports"]["entries"])
            else:
                require(name in generated and re.fullmatch(r"uid://[a-z0-9]+\s*",
                        (project / name).read_text(encoding="utf-8")), "Unexpected imported file: " + name)
        require(set(expected) <= set(actual), "Source file removed")
        frozen_sidecars = state.get("import_sidecars", {}).get(variant)
        if frozen_sidecars is not None:
            require({n: actual[n] for n in set(actual) - set(expected)} == frozen_sidecars,
                    "Generated sidecars changed after initial import")
        for name, digest in expected.items():
            if name != "override.cfg":
                require(actual[name] == digest, "Project source changed: " + name)
    # Completed evidence is append-only. This also prevents swapping a passed preflight.
    for completed in state["completed"]:
        directory = root / completed["directory"]
        for name, digest in completed["files"].items():
            require(sha(directory / name) == digest, "Completed evidence changed: " + name)


def counters(snapshot: dict, variant: str, *, measured: bool) -> None:
    require(snapshot.get("mode") == variant, "Wrong diagnostic mode")
    for name, size in (("span_usec", 27), ("span_calls", 27), ("counters", 21), ("radius_calls", 8)):
        values = snapshot.get(name, [])
        require(len(values) == size and all(type(v) is int and v >= 0 for v in values),
                "Bad diagnostic array: " + name)
    require(snapshot.get("exclusive_wall_spans") is True
            and snapshot.get("cpu_busy_time") is False
            and snapshot.get("overhead_subtracted") is False, "Invalid timing interpretation")
    if variant == "baseline":
        require(not any(v for key in ("span_usec", "span_calls", "counters", "radius_calls")
                        for v in snapshot[key]), "Baseline unexpectedly instrumented")
        return
    if variant == "count_only":
        require(not any(snapshot["span_usec"]), "Count-only read segment clock")
    calls, count = snapshot["span_calls"], snapshot["counters"]
    for actor in range(3):
        entries = count[actor]
        native = count[6 + actor]
        require(all(calls[s * 3 + actor] == entries for s in (0, 1, 4, 5, 6)),
                "Resolve span/entry mismatch")
        require(calls[6 + actor] == calls[9 + actor] == native == count[18 + actor],
                "Native/response/slide count mismatch")
        require(count[12 + actor] + count[15 + actor] == entries, "Blocked partition mismatch")
        require(count[9 + actor] <= native and count[3 + actor] <= entries, "Counter bounds")
    if measured:
        require(snapshot["radius_calls"][7] == 0, "Measured external radius calls need attribution")
        require(count[0] > 0 and count[1] > 0, "Empty enemy/hero instrumentation")


def markers(log: str, prefix: str, nonce: str, names: tuple[str, ...]) -> None:
    require(not re.search(r"SCRIPT ERROR|SHADER ERROR|Parse Error|(?:^|\n)\s*(?:ERROR|WARNING):",
                          log), "Engine diagnostics")
    for name in names:
        token = prefix + name + " "
        rows = [line[len(token):] for line in log.splitlines() if line.startswith(token)]
        require(len(rows) == 1, "Missing/duplicate marker: " + token)
        value = json.loads(rows[0])
        require(value.get("nonce") == nonce, "Stale marker")
        if name != "STARTED":
            require(value.get("ok") is True, "Terminal failure marker")


def validate_preflight(report: dict, request: dict, log: str) -> None:
    options, stage = request["options"], request["stage"]
    markers(log, "MOVEMENT_PREFLIGHT_", options["nonce"], ("STARTED", "SHUTDOWN"))
    require(report.get("ok") is True and not report.get("failures"), "Preflight failure")
    require(report.get("nonce") == options["nonce"] and report.get("audio_drained") is True,
            "Wrong preflight nonce or undrained audio")
    require(report.get("exe_sha256") == RUNTIME_SHA and report.get("source_commit") == SOURCE
            and Path(report["exe_path"]).resolve() == RUNTIME_ENGINE.resolve(),
            "Wrong engine/source provenance")
    require(Path(report["user_data_dir"]).resolve().is_relative_to(Path(request["user_root"])),
            "User data escaped short isolation")
    require(all(report.get("autoloads", {}).get(n) is True for n in AUTOLOADS), "Missing autoload")
    require(report.get("mode") == stage["variant"], "Wrong fixture variant")
    if stage["kind"] == "parse":
        require(set(report.get("scene_trees", {})) == {BOOT, OBSERVER}, "Missing scene inspection")
        require(report["scene_trees"][BOOT] == {"root": "MovementPreflight", "children": 0}
                and report["scene_trees"][OBSERVER] == {"root": "ReleaseProfile", "children": 0},
                "Scene structure mismatch")
        return
    require(report.get("resolution") == stage["size"] and report.get("steps") == STEPS,
            "Wrong fixed states/resolution")
    require(report.get("renderer") == "gl_compatibility" and report.get("audio_driver") == "Dummy"
            and report.get("driver") == "opengl3_angle", "Wrong fixture rendering/audio")
    require(report.get("seed") == 1117 and len(report.get("images", [])) == 4, "Missing fixture frames")
    trace = report.get("trace", [])
    labels = [row.get("label") for row in trace]
    require(labels == [label for _ in range(4) for label in ("rock", "zero_motion")]
            + ["pursuit", "pursuit"] + ["frame_" + str(step) for step in STEPS]
            + ["ordinary_damage", "elite_death_reuse"], "Missing/reordered behavior cases")
    for row in trace[10:14]:
        require(row.get("indices") == POOL["active_indices"] and len(row.get("enemies", [])) == 180,
                "Incomplete full-population state trace")
    require(len(report.get("diagnostics", [])) == 8, "Missing diagnostic checkpoints")
    for snapshot in report["diagnostics"]:
        counters(snapshot, stage["variant"], measured=False)
    for item, step in zip(report["images"], STEPS):
        path = Path(item["path"])
        require(path == Path(options["image_dir"]) / f"frame_{step:04}.png"
                and sha(path) == item["sha256"] and item["step"] == step, "Image provenance mismatch")
        png_size(path, stage["size"])


def png_size(path: Path, size: list[int]) -> None:
    data = path.read_bytes()
    require(data[:8] == b"\x89PNG\r\n\x1a\n" and
            [int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")] == size,
            "Missing/wrong-size actual engine PNG")


def validate_measurement(report: dict, request: dict, log: str) -> None:
    options = request["options"]
    markers(log, "MOVEMENT_DIAGNOSTIC_", options["nonce"], ("STARTED", "RESULT", "SHUTDOWN"))
    require(report.get("ok") is True and not report.get("failures"), "Measurement failure")
    require(report.get("nonce") == options["nonce"] and report.get("source_commit") == SOURCE,
            "Wrong measurement nonce/source")
    require(report.get("debug_build") is True and report.get("editor_feature") is True
            and report.get("build_context") == "diagnostic_editor_executable_external_override",
            "Not the diagnostic editor context")
    require(report.get("case") == "stress_180_fixture" and report.get("artificial_fixture") is True
            and report.get("seed") == 1117 and report.get("resolution") == [1280, 720], "Wrong workload")
    require(report.get("renderer") == "gl_compatibility" and report.get("driver") == "opengl3_angle"
            and report.get("audio_driver") == "Dummy" and report.get("vsync") == 0
            and report.get("max_fps") == 0, "Sampling controls differ")
    for name, seconds in (("warmup", 10), ("sample", 20)):
        require(report.get(name + "_requested_seconds") == seconds
                and report.get(name + "_actual_seconds", 0) >= seconds, "Timing window changed")
    frames = report.get("sample_frames", 0)
    require(type(frames) is int and frames >= 120, "Insufficient frames")
    raw = report.get("raw", {})
    for name in ("frame_ms", "draw_calls", "objects", "render_cpu_ms", "render_gpu_ms", "probe_ms"):
        values = raw.get(name, [])
        require(len(values) == frames and all(type(v) in (int, float) and math.isfinite(v) and v >= 0
                                            for v in values), "Bad retained raw samples: " + name)
    require(min(raw["frame_ms"]) > 0 and max(raw["draw_calls"]) > 0, "No real rendered frames")
    require(report.get("end_run_state", {}).get("page") == "hud", "Left gameplay")
    require(report.get("initial_pool") == POOL and report.get("population_samples_4hz"), "Missing pool")
    for row in report["population_samples_4hz"]:
        require(row["active_enemies"] == 180 and row["pool"] == POOL, "Pool drift")
    integrity = report["integrity"]
    require(integrity["exe_sha256"] == RUNTIME_SHA
            and Path(integrity["exe_path"]).resolve() == RUNTIME_ENGINE.resolve(), "Wrong actual engine")
    require(Path(integrity["user_data_dir"]).resolve().is_relative_to(Path(request["user_root"])),
            "User data escaped isolation")
    require(integrity["entry_scene"] == OBSERVER and integrity["current_scene"] == OBSERVER,
            "Wrong observer entry")
    require(integrity["runtime_resource_sha256"] == options["runtime_resource_sha256"],
            "Runtime script hashes differ")
    require(all(integrity["autoloads"].get("autoload/" + n) is True for n in AUTOLOADS), "Missing autoload")
    profile = integrity["initial_profile"]
    require(all(profile.get(k, 0) == 0 for k in ("runs", "wins", "stardust", "shards", "total_loops",
                                              "best_bloom")) and profile.get("unlocked") == ["ah_ying"]
            and profile.get("depths") == {"meadow": 1, "crystal": 1} and not profile.get("discoveries")
            and all(v == 0 for v in profile.get("buildings", {}).values()), "Profile not fresh")
    for key in ("settings", "effective_settings"):
        require(integrity[key].get("application/run/main_scene") == json.dumps(OBSERVER)
                and integrity[key].get("application/config/project_settings_override", '""') == '""',
                "Unexpected settings override")
    require(type(report.get("diagnostic_physics_steps")) is int and report["diagnostic_physics_steps"] > 0,
            "Missing physics steps")
    counters(report["movement_diagnostics"], options["diagnostic_variant"], measured=True)
    png_size(Path(options["screenshot_path"]), [1280, 720])


def compare_preflight(root: Path, state: dict, output: Path) -> dict:
    visual = module(ROOT / "tools/visual_compare.py", "movement_visual_compare")
    groups = {}
    for row in state["completed"]:
        if row["stage"]["kind"] == "behavior":
            groups.setdefault(tuple(row["stage"]["size"]), []).append(root / row["directory"])
    require(set(groups) == {(1280, 720), (1920, 1080)}, "Missing both resolutions")
    comparisons = []
    for size, directories in groups.items():
        require(len(directories) == 4, "Require B-repeat/C/T, no extra fixtures")
        reports = [read(p / "report.json") for p in directories]
        reference = reports[0]
        for index, candidate in enumerate(reports[1:], 1):
            require(candidate["trace"] == reference["trace"], "Deterministic behavior mismatch")
            for step in STEPS:
                target = output / f"{size[0]}_{index}_{step}"
                config = {"thresholds": {"max_mae": 0, "max_rmse": 0,
                          "pixel_tolerance": 0, "max_changed_fraction": 0,
                          "max_tile_mae": 0, "max_tile_changed_fraction": 0},
                          "regions": [{"name": "left", "rect": [0, 0, size[0] // 2, size[1]]},
                                      {"name": "right", "rect": [size[0] // 2, 0,
                                                                  size[0] // 2, size[1]]}]}
                result, ref, actual, mask = visual.compare(directories[0] / f"frame_{step:04}.png",
                    directories[index] / f"frame_{step:04}.png", config, False, False)
                result["fixture_state_verified_by_scheduler"] = True
                visual.write_evidence(target, result, ref, actual, mask)
                require(result["classification"] == "pixel_identical", "Full RGBA mismatch; fail stop")
                comparisons.append({"size": size, "candidate": index, "step": step,
                                    "report": str(target / "report.json")})
        def without_time(values):
            return [{k: v for k, v in snapshot.items() if k not in ("span_usec", "mode")}
                    for snapshot in values]
        require(without_time(reports[2]["diagnostics"]) == without_time(reports[3]["diagnostics"]),
                "Count/timed deterministic call counts differ")
    return {"ok": True, "comparisons": comparisons, "production_visual_acceptance": False,
            "context": "fixed-state diagnostic regression only; approved art gate remains separate"}


def next_stage(root: Path, measurement: bool) -> dict:
    root = root.resolve()
    require(root.is_dir() and not root.is_symlink() and not root.is_junction(),
            "Require the owned, physical short root")
    # Exclusive creation, never reclaim an abandoned lock automatically.
    with (root / "execution.lock").open("x", encoding="utf-8") as lock:
        lock.write(str(os.getpid()))
    state = read(root / "state.json")
    spec = read(root / "spec.json")
    try:
        require(state["status"] == "ready", "Fail-stopped/running/complete batch cannot resume")
        verify(root, spec, state)
        if measurement:
            require(state["preflight_done"] == len(stages()), "Preflight not complete")
            index = state["measurement_done"]
            require(index < 9, "Nine-run batch already complete; no extra samples")
            stage = {"kind": "measurement", "variant": ORDER[index], "timeout": 60}
        else:
            require(state["measurement_done"] == 0, "Cannot rerun preflight after measurement")
            index = state["preflight_done"]
            require(index < len(stages()), "Preflight already complete")
            stage = stages()[index]
        directory = root / f"r{len(state['completed']) + 1:02}"
        directory.mkdir()
        state.update(status="running", current_stage=stage, current_directory=directory.name)
        write(root / "state.json", state)  # Persist BEFORE launch; interrupted runs cannot be retried.
        if stage["kind"] == "compare":
            result = compare_preflight(root, state, directory)
            write(directory / "comparison.json", result)
        else:
            project = root / "p" / SHORT[stage["variant"]]
            scene = OBSERVER if measurement else BOOT
            (project / "override.cfg").write_bytes(override(scene))
            options = {"nonce": uuid.uuid4().hex, "source_commit": SOURCE,
                       "diagnostic_variant": stage["variant"], "mode": stage["kind"], "seed": 1117,
                       "exe_sha256": RUNTIME_SHA, "report_path": str(directory / "report.json"),
                       "image_dir": str(directory), "screenshot_path": str(directory / "sample.png"),
                       "case": "stress_180_fixture", "warmup_seconds": 10, "sample_seconds": 20,
                       "runtime_resource_sha256": {"res://" + name: digest for name, digest in
                           spec["projects"][stage["variant"]].items() if name.endswith(".gd")
                           and (name.startswith("diagnostic/") or name in (
                               "core/utils/movement_diagnostics.gd", "game/night/night_world.gd",
                               "components/world_mover/world_mover.gd",
                               "entities/enemies/shadows/shadow_enemy.gd",
                               "entities/player/ah_ying/lantern_hero.gd"))}}
            env = dict(os.environ, GODOT_BIN=str(ENGINE), PYTHONUTF8="1")
            for variable, leaf in {"APPDATA": "a", "LOCALAPPDATA": "l", "TEMP": "t", "TMP": "t",
                                   "TMPDIR": "t", "XDG_DATA_HOME": "a", "XDG_CONFIG_HOME": "a",
                                   "XDG_CACHE_HOME": "l"}.items():
                (directory / leaf).mkdir(exist_ok=True)
                env[variable] = str(directory / leaf)
            argv = [str(ENGINE), "--path", str(project), "--debug", "--ignore-error-breaks",
                    "--audio-driver", "Dummy", "--log-file", str(directory / "engine.log")]
            if stage["kind"] == "import":
                argv += ["--headless", "--editor", "--import"]
            elif stage["kind"] == "parse":
                argv += ["--headless", "--", json.dumps(options, ensure_ascii=False)]
            else:
                size = stage.get("size", [1280, 720])
                argv += ["--resolution", f"{size[0]}x{size[1]}", "--rendering-method", "gl_compatibility",
                         "--rendering-driver", "opengl3_angle", "--disable-vsync", "--max-fps", "0"]
                if not measurement:
                    argv += ["--fixed-fps", "60"]
                argv += ["--", json.dumps(options, ensure_ascii=False)]
            request = {"argv": argv, "stage": stage, "options": options, "user_root": str(directory / "a"),
                       "isolated_env": {k: env[k] for k in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP")}}
            write(directory / "request.json", request)
            verify(root, spec, state)
            gate = module(ROOT / "tools/release_gate.py", "movement_release_gate")
            result = gate.run_check("process", argv, env, project, directory,
                                    timeout=stage["timeout"], structured=False)
            write(directory / "process.json", result)
            require(0 < result["seconds"] <= stage["timeout"], "External time limit exceeded")
            log = (directory / "process.log").read_text(encoding="utf-8")
            if stage["kind"] != "import":
                report = read(directory / "report.json")
                (validate_measurement if measurement else validate_preflight)(report, request, log)
        verify(root, spec, state)
        if stage["kind"] == "import":
            variant = stage["variant"]
            actual = inventory(root / "p" / SHORT[variant])
            require(set(spec["generated_imports"]["entries"]) <= set(actual),
                    "Initial import did not generate all reviewed missing sidecars")
            state.setdefault("import_sidecars", {})[variant] = {
                name: actual[name] for name in set(actual) - set(spec["projects"][variant])}
        evidence = {p.relative_to(directory).as_posix(): sha(p) for p in directory.rglob("*")
                    if p.is_file() and p.relative_to(directory).parts[0] not in {"a", "l", "t"}}
        state["completed"].append({"stage": stage, "directory": directory.name, "files": evidence})
        state["measurement_done" if measurement else "preflight_done"] += 1
        state["status"] = "complete_pending_review" if state["measurement_done"] == 9 else "ready"
        state.pop("current_stage", None)
        state.pop("current_directory", None)
        write(root / "state.json", state)
        return {"ok": True, "stage": stage, "status": state["status"],
                "preflight_done": state["preflight_done"], "measurement_done": state["measurement_done"]}
    except BaseException as error:
        state.update(status="fail_stopped", error=str(error))
        write(root / "state.json", state)
        raise
    finally:
        (root / "execution.lock").unlink()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path("E:/m4"))
    parser.add_argument("--reuse-imports", type=Path,
                        help="With --prepare only: copy a validated prior import cache after source checks")
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--prepare", action="store_true")
    action.add_argument("--preflight-next", action="store_true")
    action.add_argument("--measurement-next", action="store_true")
    args = parser.parse_args()
    require(not args.reuse_imports or args.prepare, "--reuse-imports requires --prepare")
    if args.prepare:
        result = prepare(args.root, args.reuse_imports)
    elif args.preflight_next or args.measurement_next:
        result = next_stage(args.root, args.measurement_next)
    else:
        result = {"engine_started": False, "preflight": stages(), "measurement_order": ORDER,
                  "path_precheck": path_precheck(args.root.resolve()),
                  "state": read(args.root / "state.json") if (args.root / "state.json").exists() else None}
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
