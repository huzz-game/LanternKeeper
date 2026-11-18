"""Phased progression chain orchestrator with QA adapter materialization and readback gates.

Offline by default: without --execute, never launches Godot. Supports:
1. fresh_twenty (primary): fresh isolated userdata, meadow 1..10 -> crystal 1..10 (20 stages).
2. crystal_migration (explicit cross-version parent): verified 10-win meadow parent -> crystal 1..10.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/tests/progression"))
sys.path.insert(0, str(ROOT / "tools/tests/crystal_progression"))

from protocol import GAMEPLAY_USEC, Limits  # noqa: E402
from runner import run_supervised  # noqa: E402
import release_gate as gate  # noqa: E402
import strict_chain as meadow_chain  # noqa: E402
import verify_progression as meadow_verify  # noqa: E402
import verify_crystal as crystal_verify  # noqa: E402

SCHEMA = "lantern_phased_earned_chain_v1"
MEADOW_ADAPTER = "game/night/qa_phased/meadow_phased_driver.gd"
CRYSTAL_ADAPTER = "game/night/qa_phased/crystal_phased_driver.gd"
PARSE_PROBE = "game/night/qa_phased/driver_parse_probe.gd"
CRYSTAL_EXTENDS = 'extends "res://tools/tests/crystal_progression/crystal_driver.gd"'
MEADOW_EXTENDS = 'extends "res://tools/tests/progression/progression_driver.gd"'

QA_FILES = (
    "tools/tests/phased_progression/protocol.py",
    "tools/tests/phased_progression/runner.py",
    "tools/tests/phased_progression/driver.gd.template",
    "tools/tests/phased_progression/phased_chain.py",
    "tools/tests/phased_progression/test_protocol.py",
    "tools/tests/phased_progression/test_runner.py",
    "tools/tests/phased_progression/test_phased_chain.py",
)

CHAIN_LIMITS = {
    "startup_seconds": 60.0,
    "gameplay_engine_usec": GAMEPLAY_USEC,
    "delivery_grace_seconds": 1.0,
    "shutdown_seconds": 30.0,
    "cleanup_wait_seconds": 10.0,
    "restart_readback_seconds": 45.0,
    "restart_cleanup_seconds": 10.0,
    "batch_seconds": 620.0,
    "min_attempt_budget_seconds": 296.0,
    "maximum_attempts_per_batch": 2,
}

GODOT_470_MACOS_IMPORT_BUG = re.compile(
    r"^ERROR: EditorSettings not instantiated yet when getting setting "
    r"\"export/android/shutdown_adb_on_exit\"\.\n"
    r"\s+at: _EDITOR_GET \(editor/settings/editor_settings\.cpp:\d+\)\s*$",
    re.M,
)

PARSE_PROBE_SOURCE = '''extends SceneTree
## Normal-entry QA adapter parse, UID, and autoload shutdown probe.

const ADAPTERS: Array[String] = [
	"res://game/night/qa_phased/meadow_phased_driver.gd",
	"res://game/night/qa_phased/crystal_phased_driver.gd",
]


func _initialize() -> void:
	call_deferred("_probe")


func _probe() -> void:
	for required_autoload: String in ["NightProfile", "AudioManager", "Settings"]:
		if not root.has_node(required_autoload):
			push_error("Missing required autoload: " + required_autoload)
			quit(2)
			return
	var uids: Dictionary = {}
	for adapter_path: String in ADAPTERS:
		var uid_path: String = adapter_path + ".uid"
		if not FileAccess.file_exists(uid_path):
			push_error("Missing generated UID sidecar: " + uid_path)
			quit(2)
			return
		var uid_text: String = FileAccess.get_file_as_string(uid_path).strip_edges()
		if not uid_text.begins_with("uid://") or ResourceUID.text_to_id(uid_text) == ResourceUID.INVALID_ID:
			push_error("Invalid generated UID in " + uid_path)
			quit(2)
			return
		var script_res: Script = load(adapter_path) as Script
		if script_res == null or not script_res.can_instantiate():
			push_error("Adapter failed compile/load: " + adapter_path)
			quit(2)
			return
		uids[adapter_path] = uid_text
	print("LK_PHASE_PARSE_OK " + JSON.stringify({"ok": true, "uids": uids}))
	var audio: Node = root.get_node("AudioManager")
	if audio.has_method("shutdown"):
		await audio.call("shutdown")
	await process_frame
	await process_frame
	quit(0)
'''

require = meadow_verify.require
save = meadow_chain.save


def sha_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def cross_platform_isolated_env(workspace: Path, godot: Path) -> dict[str, str]:
    """Isolate user:// across Windows (APPDATA), macOS (HOME/CFFIXED_USER_HOME), and Linux (XDG)."""
    env = gate.isolated_environment(workspace, godot)
    if sys.platform == "darwin":
        home = Path(env["APPDATA"])
        (home / "Library/Application Support/Godot").mkdir(parents=True, exist_ok=True)
        (home / "Library/Caches/Godot").mkdir(parents=True, exist_ok=True)
        (home / "Library/Preferences").mkdir(parents=True, exist_ok=True)
        env["HOME"] = str(home)
        env["CFFIXED_USER_HOME"] = str(home)
    return env


def default_profile_path(user_workspace: Path) -> Path:
    userdata = user_workspace / "userdata"
    if os.name == "nt":
        return userdata / "Godot/app_userdata/Lantern Keeper/lantern_profile.json"
    if sys.platform == "darwin":
        return userdata / "Library/Application Support/Godot/app_userdata/Lantern Keeper/lantern_profile.json"
    return userdata / "godot/app_userdata/Lantern Keeper/lantern_profile.json"


def stage_spec(chain_mode: str, index: int) -> dict:
    if chain_mode == "fresh_twenty":
        require(0 <= index < 20, "fresh_twenty stage index out of range")
        if index < 10:
            depth = index + 1
            return {
                "index": index,
                "map": "meadow",
                "depth": depth,
                "seed": 1117 + index,
                "unlock_after": "hua_ling",
                "adapter": MEADOW_ADAPTER,
                "readback_driver": meadow_verify.DRIVER,
            }
        depth = index - 9
        return {
            "index": index,
            "map": "crystal",
            "depth": depth,
            "seed": crystal_verify.SEEDS[depth - 1],
            "unlock_after": "",
            "adapter": CRYSTAL_ADAPTER,
            "readback_driver": crystal_verify.DRIVER,
        }
    if chain_mode == "crystal_migration":
        require(0 <= index < 10, "crystal_migration stage index out of range")
        depth = index + 1
        return {
            "index": index,
            "map": "crystal",
            "depth": depth,
            "seed": crystal_verify.SEEDS[index],
            "unlock_after": "",
            "adapter": CRYSTAL_ADAPTER,
            "readback_driver": crystal_verify.DRIVER,
        }
    raise ValueError(f"Unsupported chain_mode: {chain_mode}")


def materialize_qa_adapters(snapshot: Path) -> dict[str, dict]:
    """Materialize meadow & crystal .gd adapters inside the isolated snapshot only."""
    template_path = snapshot / "tools/tests/phased_progression/driver.gd.template"
    require(template_path.is_file(), "Missing driver.gd.template in snapshot")
    template_text = template_path.read_text(encoding="utf-8").replace("\r\n", "\n")
    lines = template_text.split("\n")
    require(lines and lines[0] == CRYSTAL_EXTENDS, "Unexpected driver.gd.template header")
    require("func _drive(" not in template_text and "func _choose_upgrade(" not in template_text,
            "Adapter template must not override movement or upgrade selection")

    meadow_lines = [MEADOW_EXTENDS, *lines[1:]]
    meadow_bytes = "\n".join(meadow_lines).encode("utf-8")
    crystal_bytes = template_text.encode("utf-8")
    probe_bytes = PARSE_PROBE_SOURCE.encode("utf-8")

    out_dir = snapshot / "game/night/qa_phased"
    require(not out_dir.exists(), "qa_phased directory already exists in snapshot")
    out_dir.mkdir(parents=True)

    written: dict[str, dict] = {}
    for rel, data in (
        (MEADOW_ADAPTER, meadow_bytes),
        (CRYSTAL_ADAPTER, crystal_bytes),
        (PARSE_PROBE, probe_bytes),
    ):
        target = snapshot / rel
        target.write_bytes(data)
        # Never pre-create fake .uid files; Godot --import must generate real ones.
        require(not Path(str(target) + ".uid").exists(), "Unexpected pre-existing UID sidecar")
        written[rel] = {"bytes": len(data), "sha256": sha_bytes(data)}
    return written


def validate_meadow_parent(parent_ledger: dict, parent_profile: dict) -> None:
    require(parent_ledger.get("schema") in (meadow_chain.SCHEMA, SCHEMA)
            and parent_ledger.get("mode") == "earned"
            and parent_ledger.get("status") == "complete"
            and parent_ledger.get("chain_complete") is True,
            "Parent is not a completed earned meadow chain")
    runs = parent_ledger.get("runs", [])
    require(len(runs) == 10 and parent_ledger.get("natural_victory_depths") == list(range(1, 11)),
            "Parent meadow history does not contain 10 natural victories")
    for idx, entry in enumerate(runs):
        require(entry.get("index") == idx and entry.get("depth") == idx + 1
                and entry.get("seed") == 1117 + idx
                and entry.get("technical_ok") is True and entry.get("victory") is True
                and entry.get("outcome") == "victory",
                "Invalid parent meadow run entry")
    require(parent_profile == parent_ledger.get("earned_profile") == runs[-1].get("profile_after"),
            "Parent profile continuity mismatch")
    require(parent_profile.get("runs") == 10 and parent_profile.get("wins") == 10
            and parent_profile.get("depths") == {"meadow": 10, "crystal": 1},
            "Parent profile baseline counters/depths invalid")


def validate_meadow_transition_strict(report: dict, depth: int, expected: dict | None) -> dict:
    after = meadow_verify.validate_transition(report, "earned", depth, expected)
    before = report["profile_at_start"]
    per_map = after.get("best_bloom_ratio_per_map")
    require(isinstance(per_map, dict) and set(per_map) == {"meadow", "crystal"},
            "Missing per-map bloom records in meadow settlement")
    before_map = before.get("best_bloom_ratio_per_map", {"meadow": 0.0, "crystal": 0.0})
    require(abs(per_map["meadow"] - max(before_map.get("meadow", 0.0), report["max_bloom"])) < 1e-9
            and abs(per_map["crystal"] - before_map.get("crystal", 0.0)) < 1e-9,
            "Meadow run mutated crystal bloom record or missed meadow best bloom")
    return after


def require_ready(ledger: dict, *, allow_prepared: bool = False) -> None:
    allowed = ("prepared", "ready") if allow_prepared else ("ready",)
    chain_mode = ledger.get("chain_mode")
    require(ledger.get("schema") == SCHEMA and ledger.get("mode") == "earned"
            and chain_mode in ("fresh_twenty", "crystal_migration")
            and ledger.get("status") in allowed
            and ledger.get("chain_complete") is False,
            "Stopped, interrupted, complete, or foreign phased ledger cannot resume")
    expected_total = 20 if chain_mode == "fresh_twenty" else 10
    require(ledger.get("total_stages") == expected_total
            and ledger.get("limits") == CHAIN_LIMITS,
            "Phased chain limits or stage count changed")
    if chain_mode == "fresh_twenty":
        require(ledger.get("cross_version_parent") is False
                and ledger.get("from_zero_final_build") is True
                and ledger.get("baseline_profile") is None,
                "fresh_twenty chain cannot adopt a parent profile")
    else:
        require(ledger.get("cross_version_parent") is True
                and ledger.get("from_zero_final_build") is False
                and isinstance(ledger.get("baseline_profile"), dict)
                and isinstance(ledger.get("parent_evidence"), dict),
                "crystal_migration must explicitly declare cross_version_parent and parent_evidence")
    require((ledger["status"] == "prepared" and not ledger.get("import_verified") and not ledger["runs"])
            or (ledger["status"] == "ready" and ledger.get("import_verified") is True),
            "Phased ledger import state is inconsistent")
    runs = ledger["runs"]
    require(len(runs) < expected_total, "Chain already reached total stages")
    expected_profile = ledger.get("baseline_profile")
    base_runs = 0 if chain_mode == "fresh_twenty" else 10
    for idx, entry in enumerate(runs):
        spec = stage_spec(chain_mode, idx)
        require(entry.get("index") == idx
                and entry.get("map") == spec["map"]
                and entry.get("depth") == spec["depth"]
                and entry.get("seed") == spec["seed"]
                and entry.get("technical_ok") is True
                and entry.get("progression_validated") is True
                and entry.get("victory") is True
                and entry.get("outcome") == "victory",
                "History contains a gap, unvalidated run, defeat, or technical failure")
        expected_profile = entry["profile_after"]
    require(ledger.get("earned_profile") == expected_profile, "Earned profile continuity lost")
    if expected_profile is not None:
        require(expected_profile["runs"] == base_runs + len(runs)
                and expected_profile["wins"] == base_runs + len(runs),
                "Run/win counter continuity lost")


def check_chain_files(ledger: dict, reports: Path, *, check_save: bool = True) -> None:
    snapshot = Path(ledger["snapshot"])
    manifest_name = "source_manifest.json" if ledger.get("import_verified") else "input_manifest.json"
    expected_tree = json.loads((reports / manifest_name).read_text(encoding="utf-8"))
    production = json.loads((reports / "production_manifest.json").read_text(encoding="utf-8"))
    qa = json.loads((reports / "qa_manifest.json").read_text(encoding="utf-8"))
    materialized = json.loads((reports / "materialized_manifest.json").read_text(encoding="utf-8"))
    inputs = json.loads((reports / "input_manifest.json").read_text(encoding="utf-8"))
    require(set(qa).issubset(set(QA_FILES)), "Unexpected QA manifest keys")
    require(inputs == {**production, **qa, **materialized}, "Combined input manifest mismatch")
    if ledger.get("import_verified"):
        changes = gate.import_changes(inputs, expected_tree)
        require(changes == ledger.get("import_changes"), "Imported snapshot lineage drifted")
        for adapter in (MEADOW_ADAPTER, CRYSTAL_ADAPTER):
            require(adapter + ".uid" in expected_tree, f"Missing imported UID for {adapter}")
    require(gate.tree_manifest(snapshot) == expected_tree, "Frozen QA snapshot mutated")
    for rel, info in qa.items():
        local = (ROOT / rel).read_bytes().replace(b"\r\n", b"\n")
        frozen = (snapshot / rel).read_bytes().replace(b"\r\n", b"\n")
        require(sha_bytes(local) == sha_bytes(frozen), f"QA file drifted from local tool: {rel}")

    if check_save:
        if ledger["runs"]:
            prev = ledger["runs"][-1]
            save_path = Path(prev["profile_path"]).resolve()
            require(Path(ledger["workspace"]).resolve() in save_path.parents,
                    "Save path escaped isolated workspace")
            require(sha_file(save_path) == prev["profile_sha256"],
                    "Earned save mutated outside verified runs")
        elif ledger["chain_mode"] == "crystal_migration":
            save_path = Path(ledger["profile_path"]).resolve()
            require(Path(ledger["workspace"]).resolve() in save_path.parents,
                    "Migration save path escaped isolated workspace")
            require(sha_file(save_path) == ledger["parent_evidence"]["parent_save_sha256"],
                    "Seeded parent save mutated before first crystal run")
        else:
            save_path = Path(ledger["profile_path"]).resolve()
            require(not save_path.exists(), "Fresh chain must not pre-populate a save file")


def prepare_offline(revision: str, chain_mode: str = "fresh_twenty", *,
                    reports_root: Path | None = None,
                    parent_ledger_path: Path | None = None,
                    parent_save_path: Path | None = None) -> tuple[dict, Path]:
    require(chain_mode in ("fresh_twenty", "crystal_migration"), "Invalid chain_mode")
    chain_id = time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}"
    base_reports = reports_root or (ROOT / "build/phased_Chains")
    reports = (base_reports / chain_id).resolve()
    reports.mkdir(parents=True, exist_ok=False)
    workspace = Path(tempfile.mkdtemp(prefix="lk_phased_chain_")).resolve()
    snapshot = workspace / "source"
    user_ws = workspace / "users/earned"
    profile_path = default_profile_path(user_ws)
    ledger_path = reports / "ledger.json"

    parent_evidence = None
    baseline_profile = None
    parent_bytes = b""
    if chain_mode == "crystal_migration":
        require(parent_ledger_path is not None and parent_save_path is not None,
                "crystal_migration requires --parent-ledger and --parent-save")
        p_ledger = json.loads(parent_ledger_path.read_bytes())
        parent_bytes = parent_save_path.read_bytes()
        baseline_profile = json.loads(parent_bytes)
        validate_meadow_parent(p_ledger, baseline_profile)
        parent_evidence = {
            "parent_ledger_path": str(parent_ledger_path.resolve()),
            "parent_save_path": str(parent_save_path.resolve()),
            "parent_ledger_sha256": sha_file(parent_ledger_path),
            "parent_save_sha256": sha_bytes(parent_bytes),
            "parent_source_commit": p_ledger.get("source_commit"),
        }

    total_stages = 20 if chain_mode == "fresh_twenty" else 10
    ledger: dict = {
        "schema": SCHEMA,
        "chain_id": chain_id,
        "mode": "earned",
        "chain_mode": chain_mode,
        "cross_version_parent": chain_mode == "crystal_migration",
        "from_zero_final_build": chain_mode == "fresh_twenty",
        "total_stages": total_stages,
        "status": "preparing",
        "import_verified": False,
        "chain_complete": False,
        "runs": [],
        "natural_victory_stages": [],
        "baseline_profile": copy.deepcopy(baseline_profile),
        "earned_profile": copy.deepcopy(baseline_profile),
        "parent_evidence": parent_evidence,
        "limits": copy.deepcopy(CHAIN_LIMITS),
        "workspace": str(workspace),
        "snapshot": str(snapshot),
        "user_workspace": str(user_ws),
        "profile_path": str(profile_path),
        "protocol": "lantern_phased_watchdog_v1",
        "scope": "Headless fixed-60 natural progression under phased watchdog; not rendered FPS or visual approval",
    }
    save(ledger_path, ledger)
    try:
        commit, production = meadow_chain.snapshot_commit(ROOT, revision, snapshot)
        ledger["source_commit"] = commit
        # Overlay current QA phased_progression files if newer/uncommitted only when testing,
        # OR verify committed QA files match ROOT.
        qa_manifest: dict[str, dict] = {}
        for rel in QA_FILES:
            src_file = ROOT / rel
            if not src_file.is_file():
                continue
            target = snapshot / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            data = src_file.read_bytes()
            if target.is_file():
                # If already committed in production, remove from production dict so manifests stay disjoint.
                production.pop(rel, None)
            target.write_bytes(data)
            qa_manifest[rel] = {"bytes": len(data), "sha256": sha_bytes(data)}

        materialized = materialize_qa_adapters(snapshot)
        save(reports / "production_manifest.json", production)
        save(reports / "qa_manifest.json", qa_manifest)
        save(reports / "materialized_manifest.json", materialized)
        combined = gate.tree_manifest(snapshot)
        save(reports / "input_manifest.json", combined)
        ledger["input_fingerprint"] = meadow_verify.fingerprint(combined)

        if chain_mode == "crystal_migration":
            profile_path.parent.mkdir(parents=True, exist_ok=True)
            profile_path.write_bytes(parent_bytes)
        else:
            user_ws.mkdir(parents=True, exist_ok=True)

        ledger["status"] = "prepared"
        check_chain_files(ledger, reports)
    except Exception as exc:
        ledger.update(status="stopped_technical", error=f"{type(exc).__name__}: {exc}")
    save(ledger_path, ledger)
    return ledger, ledger_path


def _run_import_checked(godot: Path, snapshot: Path, env: dict[str, str], reports: Path) -> None:
    proc = subprocess.Popen(
        [str(godot), "--headless", "--path", str(snapshot), "--import"],
        cwd=snapshot, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        encoding="utf-8", errors="replace", start_new_session=os.name != "nt",
    )
    try:
        stdout, stderr = proc.communicate(timeout=120)
    except subprocess.TimeoutExpired as exc:
        gate.stop_process_tree(proc, None)
        raise RuntimeError("import timed out") from exc
    output = stdout + "\n" + stderr
    (reports / "import.log").write_text(output, encoding="utf-8")
    stripped = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", output)
    if sys.platform == "darwin":
        stripped = GODOT_470_MACOS_IMPORT_BUG.sub("", stripped)
    gate.verify_output(stripped, proc.returncode, False)


def initialize_engine(ledger: dict, ledger_path: Path, godot: Path) -> None:
    require_ready(ledger, allow_prepared=True)
    require(ledger["status"] == "prepared", "Chain engine snapshot already initialized")
    reports = ledger_path.parent
    ledger["status"] = "importing"
    save(ledger_path, ledger)
    try:
        check_chain_files(ledger, reports)
        snapshot = Path(ledger["snapshot"])
        skill = snapshot / ".agents/skills/godot/scripts"
        env = cross_platform_isolated_env(Path(ledger["workspace"]) / "import_user", godot)
        _run_import_checked(godot, snapshot, env, reports)
        for adapter in (MEADOW_ADAPTER, CRYSTAL_ADAPTER):
            uid_file = snapshot / (adapter + ".uid")
            require(uid_file.is_file() and uid_file.read_text(encoding="utf-8").strip().startswith("uid://"),
                    f"Godot --import did not generate valid UID for {adapter}")
        gate.run_check("lint", [sys.executable, str(skill / "debug/lint_project.py"), str(snapshot)],
                       env, snapshot, reports, timeout=60)
        gate.run_check("validate", [sys.executable, str(skill / "debug/validate_project.py"),
                                    str(snapshot), "--warnings-as-errors"],
                       env, snapshot, reports, timeout=180)
        gate.run_check("adapter_parse_probe",
                       [str(godot), "--headless", "--debug", "--ignore-error-breaks",
                        "--path", str(snapshot), "--script", "res://" + PARSE_PROBE],
                       env, snapshot, reports, timeout=60, structured=False)
        probe_log = (reports / "adapter_parse_probe.log").read_text(encoding="utf-8")
        require("LK_PHASE_PARSE_OK " in probe_log, "Adapter parse probe did not emit success marker")
        before = json.loads((reports / "input_manifest.json").read_text(encoding="utf-8"))
        after = gate.tree_manifest(snapshot)
        ledger["import_changes"] = gate.import_changes(before, after)
        save(reports / "source_manifest.json", after)
        ledger.update(import_verified=True, status="ready")
        check_chain_files(ledger, reports)
    except Exception as exc:
        ledger.update(status="stopped_technical", error=f"{type(exc).__name__}: {exc}")
    save(ledger_path, ledger)


def run_phased_case(godot: Path, ledger: dict, reports: Path, index: int) -> dict:
    snapshot = Path(ledger["snapshot"])
    user_ws = Path(ledger["user_workspace"])
    env = cross_platform_isolated_env(user_ws, godot)
    spec = stage_spec(ledger["chain_mode"], index)
    stage_map = spec["map"]
    depth = spec["depth"]
    seed = spec["seed"]
    expected_before = ledger["earned_profile"]
    attempt_id = re.sub(r"[^A-Za-z0-9_-]", "_",
                        f"{ledger['chain_id']}_s{index:02d}_{stage_map}_d{depth}")[:80]
    options = {
        "mode": "earned",
        "depth": depth,
        "seed": seed,
        "unlock_after": spec["unlock_after"],
        "isolated_user_root": env["APPDATA"],
        "expected_profile": expected_before or {},
    }
    folder = reports / f"stage_{index:02d}_{stage_map}_depth_{depth}"
    folder.mkdir(parents=False, exist_ok=False)
    save(folder / "options.json", options)
    entry: dict = {
        "index": index,
        "attempt_id": attempt_id,
        "map": stage_map,
        "depth": depth,
        "seed": seed,
        "technical_ok": False,
        "progression_validated": False,
        "victory": False,
        "report_dir": str(folder),
    }
    started = time.monotonic()
    cmd = [
        str(godot), "--headless", "--fixed-fps", "60", "--debug", "--verbose",
        "--ignore-error-breaks", "--path", str(snapshot), "--script",
        "res://" + spec["adapter"], "--", json.dumps(options),
    ]
    limits = Limits(
        startup=CHAIN_LIMITS["startup_seconds"],
        delivery_grace=CHAIN_LIMITS["delivery_grace_seconds"],
        shutdown=CHAIN_LIMITS["shutdown_seconds"],
    )
    supervised = run_supervised(cmd, snapshot, env, folder / "supervised", attempt_id, limits)
    save(folder / "supervised.json", supervised)
    if not supervised.get("technical_ok"):
        entry["error"] = f"WatchdogFailure: {supervised.get('failure')}"
        entry["wall_seconds"] = round(time.monotonic() - started, 3)
        save(folder / "summary.json", entry)
        return entry

    try:
        result = supervised["application_result"]
        require(isinstance(result, dict), "Missing application_result")
        # Also verify zero engine diagnostics across stdout via parse_record.
        stdout_text = Path(supervised["stdout"]).read_text(encoding="utf-8")
        parsed_result = meadow_verify.parse_record(stdout_text, meadow_verify.RESULT)
        require(parsed_result == result, "Parsed PROGRESSION_RESULT differs from watchdog capture")
        save(folder / "result.json", result)

        if stage_map == "meadow":
            after = validate_meadow_transition_strict(result, depth, expected_before)
        else:
            require(expected_before is not None, "Crystal stage requires earned prior profile")
            after = crystal_verify.validate_transition(result, depth, expected_before)

        disk_profile = meadow_verify.verified_profile_file(Path(env["APPDATA"]), result["user_data_dir"])
        require(disk_profile.resolve() == Path(ledger["profile_path"]).resolve(),
                "Engine user_data_dir resolved to unexpected profile path")
        require(json.loads(disk_profile.read_text(encoding="utf-8")) == after,
                "On-disk profile payload differs from validated post-settlement state")
        (folder / "profile_after_run.json").write_bytes(disk_profile.read_bytes())

        probe_options = {**options, "readback_only": True, "expected_profile": after}
        readback_cmd = [
            str(godot), "--headless", "--fixed-fps", "60", "--debug", "--verbose",
            "--ignore-error-breaks", "--path", str(snapshot), "--script",
            str(snapshot / spec["readback_driver"]), "--", json.dumps(probe_options),
        ]
        meadow_verify.run_night(
            readback_cmd, env, snapshot, folder / "restart.log",
            CHAIN_LIMITS["restart_readback_seconds"],
        )
        probe = meadow_verify.parse_record(
            (folder / "restart.log").read_text(encoding="utf-8"), meadow_verify.READBACK
        )
        save(folder / "restart.json", probe)
        if stage_map == "meadow":
            meadow_verify.validate_readback(probe, after, "earned")
        else:
            crystal_verify.validate_readback(probe, after)

        probe_disk = meadow_verify.verified_profile_file(Path(env["APPDATA"]), probe["user_data_dir"])
        require(probe_disk == disk_profile
                and json.loads(disk_profile.read_text(encoding="utf-8")) == after,
                "Independent readback process altered or switched profile")

        entry.update(
            technical_ok=True,
            progression_validated=True,
            victory=bool(result["victory"]),
            outcome=str(result["reason"]),
            game_seconds=result["time"],
            profile_after=after,
            profile_path=str(disk_profile),
            profile_sha256=sha_file(disk_profile),
            character_purchase=result.get("character_purchase", {"requested": "", "attempted": False}),
        )
    except Exception as exc:
        entry.update(
            technical_ok=False,
            progression_validated=False,
            error=f"{type(exc).__name__}: {exc}",
        )
    entry["wall_seconds"] = round(time.monotonic() - started, 3)
    save(folder / "summary.json", entry)
    return entry


def execute_batch(ledger: dict, ledger_path: Path, godot: Path, attempts: int, *,
                  case_runner=None, file_checker=None, clock=time.monotonic) -> dict:
    require_ready(ledger)
    require(1 <= attempts <= CHAIN_LIMITS["maximum_attempts_per_batch"],
            "Each batch permits at most two attempts")
    case_runner = case_runner or run_phased_case
    file_checker = file_checker or check_chain_files
    reports = ledger_path.parent
    deadline = clock() + CHAIN_LIMITS["batch_seconds"]
    ledger.pop("batch_stop", None)
    remaining = ledger["total_stages"] - len(ledger["runs"])
    for _slot in range(min(attempts, remaining)):
        require_ready(ledger)
        if deadline - clock() < CHAIN_LIMITS["min_attempt_budget_seconds"]:
            ledger["batch_stop"] = "insufficient_budget_for_phased_run_and_readback"
            save(ledger_path, ledger)
            break
        index = len(ledger["runs"])
        spec = stage_spec(ledger["chain_mode"], index)
        entry: dict = {
            "index": index,
            "map": spec["map"],
            "depth": spec["depth"],
            "seed": spec["seed"],
            "technical_ok": False,
            "progression_validated": False,
            "victory": False,
        }
        try:
            file_checker(ledger, reports, check_save=True)
            ledger["status"] = "running"
            ledger["in_flight_stage"] = {"index": index, "map": spec["map"], "depth": spec["depth"]}
            save(ledger_path, ledger)
            entry = case_runner(godot, ledger, reports, index)
            file_checker(ledger, reports, check_save=False)
            require(entry.get("index") == index
                    and entry.get("map") == spec["map"]
                    and entry.get("depth") == spec["depth"]
                    and entry.get("seed") == spec["seed"],
                    "Case runner returned mismatched stage identity")
        except Exception as exc:
            entry.update(
                technical_ok=False,
                progression_validated=False,
                error=f"{type(exc).__name__}: {exc}",
            )
        ledger["runs"].append(entry)
        ledger.pop("in_flight_stage", None)
        if entry.get("technical_ok") is not True or entry.get("progression_validated") is not True:
            ledger["status"] = "stopped_technical"
        elif entry.get("victory") is not True or entry.get("outcome") != "victory":
            ledger["earned_profile"] = entry["profile_after"]
            ledger["status"] = "stopped_defeat"
        else:
            ledger["earned_profile"] = entry["profile_after"]
            ledger["status"] = "complete" if index + 1 == ledger["total_stages"] else "ready"
        ledger["natural_victory_stages"] = [
            {"index": r["index"], "map": r["map"], "depth": r["depth"]}
            for r in ledger["runs"]
            if r.get("technical_ok") and r.get("progression_validated") and r.get("victory")
        ]
        ledger["chain_complete"] = ledger["status"] == "complete"
        save(ledger_path, ledger)
        print(json.dumps({
            "ledger": str(ledger_path),
            "stage": index,
            "map": spec["map"],
            "depth": spec["depth"],
            "status": ledger["status"],
            "victory": entry.get("victory", False),
        }), flush=True)
        if ledger["status"] != "ready":
            break
    return ledger


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--prepare-offline", metavar="COMMIT",
                        help="Prepare frozen QA snapshot and manifests without starting Godot")
    source.add_argument("--resume", type=Path, help="Existing prepared/ready phased ledger.json")
    parser.add_argument("--chain-mode", choices=("fresh_twenty", "crystal_migration"),
                        default="fresh_twenty")
    parser.add_argument("--parent-ledger", type=Path)
    parser.add_argument("--parent-save", type=Path)
    parser.add_argument("--reports-root", type=Path)
    parser.add_argument("--runs", type=int, choices=(1, 2), default=2)
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args(argv)

    if args.prepare_offline:
        require(not args.execute, "--prepare-offline cannot be combined with --execute")
        ledger, path = prepare_offline(
            args.prepare_offline,
            args.chain_mode,
            reports_root=args.reports_root,
            parent_ledger_path=args.parent_ledger,
            parent_save_path=args.parent_save,
        )
        print(json.dumps({
            "ledger": str(path),
            "status": ledger["status"],
            "chain_mode": ledger["chain_mode"],
            "cross_version_parent": ledger["cross_version_parent"],
            "engine_started": False,
        }))
        return 0 if ledger["status"] == "prepared" else 1

    path = args.resume.resolve()
    ledger = json.loads(path.read_text(encoding="utf-8"))
    require_ready(ledger, allow_prepared=True)
    if not args.execute:
        print(json.dumps({
            "status": "offline_plan_only",
            "engine_started": False,
            "ledger": str(path),
            "chain_mode": ledger["chain_mode"],
            "completed_runs": len(ledger["runs"]),
            "total_stages": ledger["total_stages"],
            "runs_requested": args.runs,
            "limits": CHAIN_LIMITS,
        }))
        return 0

    godot = Path(os.environ.get("GODOT_BIN", ""))
    require(godot.is_file(), "Set GODOT_BIN to an explicit Godot executable")
    require(not any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")),
            "Portable Godot bypasses isolated userdata")
    if ledger["status"] == "prepared":
        initialize_engine(ledger, path, godot)
    if ledger["status"] == "ready":
        execute_batch(ledger, path, godot, args.runs)
    print(json.dumps({
        "ledger": str(path),
        "status": ledger["status"],
        "chain_complete": ledger["chain_complete"],
        "completed_runs": len(ledger["runs"]),
    }), flush=True)
    return 0 if ledger["status"] in ("ready", "complete") else 1


if __name__ == "__main__":
    raise SystemExit(main())
