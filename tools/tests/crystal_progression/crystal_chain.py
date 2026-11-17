"""Earned crystal child chain. Offline preparation is separate from engine execution."""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import time

import verify_crystal as verify

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/tests/progression"))
import strict_chain as parent

require = verify.require
save = parent.save
SCHEMA = "lantern_crystal_earned_child_v1"
SOURCE_COMMIT = "cca4deefa219392ba9c75681fb4ea1a5775775ee"
PARENT_ID = "20261118_041809_6464"
PARENT_LEDGER_SHA = "d99e2f06844778bc904dd38987011f1bc9024d8009ad390fdb1c0f4d2309d3d1"
PARENT_SAVE_SHA = "8c87390cd906b01e67060741dfd65531cc96abbd28eda22d4ba17e3b8d33a9eb"
ARCHIVE = ROOT / "docs/reviews/2026_11_18_strict_earned_batch_05"
PARENT_LEDGER = ROOT / "build/strict_earned_chain" / PARENT_ID / "ledger.json"
REPORTS = ROOT / "build/crystal_earned_chain" / PARENT_ID
QA_FILES = tuple("tools/tests/crystal_progression/" + name for name in (
    "crystal_chain.py", "verify_crystal.py", "crystal_driver.gd", "test_crystal_chain.py"))


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def validate_parent(value: dict, profile: dict) -> None:
    require(value.get("schema") == parent.SCHEMA and value.get("mode") == "earned"
            and value.get("status") == "complete" and value.get("chain_complete") is True
            and value.get("source_commit") == SOURCE_COMMIT, "Parent is not completed frozen chain")
    require(value.get("natural_victory_depths") == list(range(1, 11))
            and len(value["runs"]) == 10, "Incomplete parent history")
    for index, entry in enumerate(value["runs"]):
        require(entry.get("depth") == index + 1 and entry.get("index") == index
                and entry.get("seed") == 1117 + index and entry.get("technical_ok") is True
                and entry.get("victory") is True and entry.get("outcome") == "victory",
                "Invalid parent attempt")
    require(profile == value["earned_profile"] == value["runs"][-1]["profile_after"],
            "Parent profile continuity mismatch")
    require(profile["runs"] == profile["wins"] == 10
            and profile["depths"] == {"meadow": 10, "crystal": 1}, "Wrong parent baseline")


def read_parent() -> tuple[dict, bytes]:
    require(sha(PARENT_LEDGER) == PARENT_LEDGER_SHA
            and sha(ARCHIVE / "ledger.json") == PARENT_LEDGER_SHA, "Parent ledger hash changed")
    value = json.loads(PARENT_LEDGER.read_text(encoding="utf-8"))
    data = (ARCHIVE / "final_profile.json").read_bytes()
    require(hashlib.sha256(data).hexdigest() == PARENT_SAVE_SHA
            and sha(Path(value["runs"][-1]["profile_path"])) == PARENT_SAVE_SHA,
            "Parent save hash changed")
    validate_parent(value, json.loads(data))
    parent.check_resume_files(value, PARENT_LEDGER.parent)
    return value, data


def require_ready(value: dict, *, prepared: bool = False) -> None:
    allowed = ("prepared", "ready") if prepared else ("ready",)
    require(value.get("schema") == SCHEMA and value.get("mode") == "earned"
            and value.get("map") == "crystal" and value.get("status") in allowed
            and value.get("target_depth") == 10 and value.get("chain_complete") is False,
            "Stopped, interrupted, complete or foreign child cannot resume")
    require(value.get("seeds") == list(verify.SEEDS) and value.get("limits") == parent.LIMITS
            and value.get("source_commit") == SOURCE_COMMIT, "Child policy changed")
    require(value.get("parent_chain_id") == PARENT_ID
            and value.get("parent_ledger_sha256") == PARENT_LEDGER_SHA
            and value.get("parent_save_sha256") == PARENT_SAVE_SHA, "Parent anchor changed")
    require(value["baseline_profile"] == json.loads((ARCHIVE / "final_profile.json").read_bytes()),
            "Parent baseline payload changed")
    require((value["status"] == "prepared" and not value.get("import_verified")
             and not value["runs"]) or (value["status"] == "ready" and value.get("import_verified")),
            "Child import state is inconsistent")
    runs = value["runs"]
    require(len(runs) < 10, "Child already reached ten attempts")
    expected = value["baseline_profile"]
    for index, entry in enumerate(runs):
        require(entry.get("index") == index and entry.get("depth") == index + 1
                and entry.get("seed") == verify.SEEDS[index] and entry.get("map") == "crystal"
                and entry.get("technical_ok") is True and entry.get("victory") is True
                and entry.get("outcome") == "victory", "Gap, repeat or failed child history")
        expected = entry["profile_after"]
    require(value["earned_profile"] == expected
            and expected["runs"] == expected["wins"] == 10 + len(runs)
            and expected["depths"] == {"meadow": 10, "crystal": len(runs) + 1},
            "Child counter/depth continuity lost")


def check_files(value: dict, reports: Path, *, check_save: bool = True) -> None:
    read_parent()
    snapshot = Path(value["snapshot"])
    manifest_name = "source_manifest.json" if value.get("import_verified") else "input_manifest.json"
    expected = json.loads((reports / manifest_name).read_text(encoding="utf-8"))
    production = json.loads((reports / "production_manifest.json").read_bytes())
    qa = json.loads((reports / "qa_manifest.json").read_bytes())
    require(production == json.loads((PARENT_LEDGER.parent / "input_manifest.json").read_bytes())
            and set(qa) == set(QA_FILES), "Production or QA manifest membership changed")
    inputs = json.loads((reports / "input_manifest.json").read_bytes())
    require(inputs == {**production, **qa}, "Combined manifest changed")
    if value.get("import_verified"):
        require(parent.import_changes(inputs, expected) == value["import_changes"],
                "Imported source lineage changed")
    require(parent.tree_manifest(snapshot) == expected, "Child snapshot changed")
    parent.check_tool_version(snapshot)
    for name, item in qa.items():
        require(sha(ROOT / name) == item["sha256"] and sha(snapshot / name) == item["sha256"],
                "New QA helper changed: " + name)
    path = Path(value["profile_path"]).resolve()
    require(Path(value["workspace"]).resolve() in path.parents, "Child save escaped workspace")
    require(path != Path(json.loads(PARENT_LEDGER.read_bytes())["runs"][-1]["profile_path"]).resolve(),
            "Child aliases parent save")
    if check_save:
        expected_sha = value["runs"][-1]["profile_sha256"] if value["runs"] else PARENT_SAVE_SHA
        require(sha(path) == expected_sha, "Child save changed outside verified settlement")
    before = value["baseline_profile"]
    for entry in value["runs"]:
        case = reports / f"case_{entry['index']:03d}_depth_{entry['depth']}"
        require(entry.get("technical_ok") is True, "Failed history cannot continue")
        after = verify.validate_transition(json.loads((case / "result.json").read_bytes()),
                                           entry["depth"], before)
        verify.validate_readback(json.loads((case / "restart.json").read_bytes()), after)
        require(after == entry["profile_after"]
                and sha(case / "profile_after_run.json") == entry["profile_sha256"],
                "Prior child evidence changed")
        before = after


def prepare_offline() -> Path:
    """Single deterministic child location refuses recreation, even after a failed attempt."""
    previous, data = read_parent()
    REPORTS.mkdir(parents=True, exist_ok=False)
    path = REPORTS / "ledger.json"
    workspace = Path(tempfile.mkdtemp(prefix="lk_crystal_"))
    snapshot = workspace / "source"
    value = {"schema": SCHEMA, "mode": "earned", "map": "crystal", "target_depth": 10,
             "status": "preparing", "source_commit": SOURCE_COMMIT, "runs": [],
             "seeds": list(verify.SEEDS), "limits": copy.deepcopy(parent.LIMITS),
             "chain_complete": False, "natural_victory_depths": [], "import_verified": False,
             "parent_chain_id": PARENT_ID, "parent_archive_commit": "2cfc3d7",
             "parent_ledger_sha256": PARENT_LEDGER_SHA, "parent_save_sha256": PARENT_SAVE_SHA,
             "parent_ledger_path": str(PARENT_LEDGER),
             "parent_profile_path": previous["runs"][-1]["profile_path"],
             "workspace": str(workspace), "snapshot": str(snapshot),
             "baseline_profile": json.loads(data), "earned_profile": json.loads(data)}
    save(path, value)
    try:
        commit, production = parent.snapshot_commit(ROOT, SOURCE_COMMIT, snapshot)
        require(commit == SOURCE_COMMIT, "Wrong production snapshot")
        require(production == json.loads((PARENT_LEDGER.parent / "input_manifest.json").read_bytes()),
                "Production files differ from parent inputs")
        save(REPORTS / "production_manifest.json", production)
        qa = {}
        for name in QA_FILES:
            target = snapshot / name
            require(not target.exists(), "QA overlay would replace frozen source")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes((ROOT / name).read_bytes())
            qa[name] = {"bytes": target.stat().st_size, "sha256": sha(target)}
        save(REPORTS / "qa_manifest.json", qa)
        save(REPORTS / "input_manifest.json", parent.tree_manifest(snapshot))
        # Windows Godot default user:// path, verified again from actual engine output later.
        profile = workspace / "users/earned/userdata/Godot/app_userdata/Lantern Keeper/lantern_profile.json"
        profile.parent.mkdir(parents=True)
        profile.write_bytes(data)
        value["profile_path"] = str(profile)
        value["status"] = "prepared"
        check_files(value, REPORTS)
    except Exception as error:
        value.update(status="stopped_technical", error=f"{type(error).__name__}: {error}")
    save(path, value)
    return path


def initialize_engine(value: dict, path: Path, godot: Path) -> None:
    require_ready(value, prepared=True)
    require(value["status"] == "prepared", "Already initialized")
    value["status"] = "importing"
    save(path, value)
    try:
        check_files(value, path.parent)
        snapshot = Path(value["snapshot"])
        env = parent.isolated_environment(Path(value["workspace"]) / "import_user", godot)
        parent.run_check("import", [str(godot), "--headless", "--path", str(snapshot), "--import"],
                         env, snapshot, path.parent, timeout=120, structured=False)
        parent.run_check("driver_parse", [str(godot), "--headless", "--path", str(snapshot),
                         "--script", "res://" + verify.DRIVER, "--check-only"],
                         env, snapshot, path.parent, timeout=30, structured=False)
        before = json.loads((path.parent / "input_manifest.json").read_bytes())
        after = parent.tree_manifest(snapshot)
        value["import_changes"] = parent.import_changes(before, after)
        save(path.parent / "source_manifest.json", after)
        value.update(import_verified=True, status="ready")
        check_files(value, path.parent)
    except Exception as error:
        value.update(status="stopped_technical", error=f"{type(error).__name__}: {error}")
    save(path, value)


def execute_batch(value: dict, path: Path, godot: Path, attempts: int, *,
                  runner=None, checker=None, clock=time.monotonic) -> None:
    require_ready(value)
    require(1 <= attempts <= 2, "At most two attempts per window")
    runner, checker = runner or verify.run_case, checker or check_files
    deadline = clock() + parent.LIMITS["batch_seconds"]
    for _slot in range(min(attempts, 10 - len(value["runs"]))):
        require_ready(value)
        if deadline - clock() < 195:
            value["batch_stop"] = "insufficient_budget_for_full_run_and_restart"
            save(path, value)
            break
        index = len(value["runs"])
        entry = {"index": index, "depth": index + 1, "seed": verify.SEEDS[index],
                 "map": "crystal", "technical_ok": False, "victory": False}
        try:
            checker(value, path.parent)
            value.update(status="running", in_flight_depth=index + 1)
            save(path, value)
            entry = runner(godot, value, path.parent, index)
            checker(value, path.parent, check_save=False)
            require(entry.get("index") == index and entry.get("depth") == index + 1
                    and entry.get("seed") == verify.SEEDS[index] and entry.get("map") == "crystal",
                    "Runner returned different attempt")
        except Exception as error:
            entry.update(technical_ok=False, error=f"{type(error).__name__}: {error}")
        value["runs"].append(entry)
        value.pop("in_flight_depth", None)
        if entry.get("technical_ok") is not True:
            value["status"] = "stopped_technical"
        else:
            value["earned_profile"] = entry["profile_after"]
            value["status"] = ("complete" if index == 9 else "ready") if (
                entry.get("victory") is True and entry.get("outcome") == "victory") else "stopped_defeat"
        value["chain_complete"] = value["status"] == "complete"
        value["natural_victory_depths"] = [e["depth"] for e in value["runs"]
                                            if e.get("technical_ok") and e.get("victory")]
        save(path, value)
        print(json.dumps({"ledger": str(path), "depth": index + 1, "status": value["status"]}),
              flush=True)
        if value["status"] != "ready":
            break


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--prepare-offline", action="store_true")
    source.add_argument("--resume", type=Path)
    parser.add_argument("--runs", type=int, choices=(1, 2), default=2)
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args(argv)
    if args.prepare_offline:
        require(not args.execute, "Offline preparation cannot execute Godot")
        path = prepare_offline()
        value = json.loads(path.read_bytes())
        print(json.dumps({"ledger": str(path), "status": value["status"], "engine_started": False}))
        return 0 if value["status"] == "prepared" else 1
    path = args.resume.resolve()
    require(path == (REPORTS / "ledger.json").resolve(), "Only the fixed child ledger can resume")
    value = json.loads(path.read_bytes())
    require_ready(value, prepared=True)
    if not args.execute:
        print(json.dumps({"status": "offline_plan_only", "engine_started": False,
                          "ledger": str(path), "seeds": value["seeds"], "runs": args.runs}))
        return 0
    godot = Path(os.environ.get("GODOT_BIN", ""))
    require(godot.is_file(), "Set explicit GODOT_BIN")
    require(not any((godot.parent / name).exists() for name in ("_sc_", "._sc_")),
            "Portable Godot bypasses isolated userdata")
    if value["status"] == "prepared":
        initialize_engine(value, path, godot)
    if value["status"] == "ready":
        execute_batch(value, path, godot, args.runs)
    return 0 if value["status"] in ("ready", "complete") else 1


if __name__ == "__main__":
    raise SystemExit(main())
