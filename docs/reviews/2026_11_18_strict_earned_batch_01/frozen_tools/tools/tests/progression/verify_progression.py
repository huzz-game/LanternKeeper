"""Bounded natural progression QA, prepared separately from the first-night gate.

No engine runs without --execute. Each run uses the real application, then a new
process reads the saved profile. Earned chains and synthetic depth fixtures never
share a profile. Failed battles, timeouts and incomplete coverage remain visible.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools"))
from playtest_nights import run_night, save_report  # noqa: E402
from release_gate import (  # noqa: E402
    import_changes, isolated_environment, make_snapshot, run_check, tree_manifest,
)

DRIVER = "tools/tests/progression/progression_driver.gd"
RESULT = "PROGRESSION_RESULT "
READBACK = "PROGRESSION_READBACK "
BATCH_SECONDS = 540.0
RUN_SECONDS = 150.0
PROFILE_NAME = "lantern_profile.json"


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def fingerprint(data: dict) -> str:
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()


def fresh_profile(profile: dict) -> bool:
    return (all(profile.get(k) == 0 for k in
                ("runs", "wins", "stardust", "shards", "total_loops", "best_bloom"))
            and profile.get("unlocked") == ["ah_ying"]
            and profile.get("discoveries") == []
            and set(profile.get("depths", {})) == {"meadow", "crystal"}
            and all(d == 1 for d in profile["depths"].values())
            and all(rank == 0 for rank in profile.get("buildings", {}).values()))


def validate_transition(report: dict, mode: str, depth: int, expected: dict | None) -> dict:
    """Check provenance and persistent deltas without inventing a reward formula."""
    require(mode in ("earned", "fixture") and 1 <= depth <= 10, "Invalid mode/depth")
    require(report.get("mode") == mode and report.get("depth") == depth, "Wrong run mode/depth")
    require(report.get("hero") == "ah_ying" and report.get("map") == "meadow", "Wrong hero/map")
    require(report.get("completed") is True and report.get("settled") is True
            and report.get("returned_to_menu") is True, "Run did not finish and settle normally")
    require(report.get("reason") in ("victory", "defeat"), "Non-natural terminal reason")
    victory = report["reason"] == "victory"
    require(report.get("victory") is victory and report.get("revives") == 0,
            "Victory mismatch or unexpected revive")
    require(not victory or report.get("bosses_defeated", 0) >= 1,
            "Victory without a naturally defeated boss")
    require(report.get("unlock_fixture") is (mode == "fixture")
            and report.get("earned_progress_chain") is (mode == "earned")
            and report.get("fixture_is_earned_progress") is False, "Provenance mismatch")
    loaded = report["loaded_profile"]
    before = report["profile_at_start"]
    settled = report["profile_after_settlement"]
    after = report["profile_after"]
    if expected is None:
        require(fresh_profile(loaded), "Initial profile is not fresh")
    else:
        require(loaded == expected, "Process restart did not load the expected prior profile")
    if mode == "fixture":
        require(expected is None and fresh_profile(loaded), "Fixture reused an earned profile")
        fixture = json.loads(json.dumps(loaded))
        fixture["depths"]["meadow"] = depth
        require(before == fixture, "Fixture changed something other than the meadow depth")
        require(report.get("profile_changes") == {
            "depths": {"before": loaded["depths"], "after": fixture["depths"]}},
            "Fixture delta was not disclosed exactly")
    else:
        require(before == loaded and report.get("profile_changes") == {},
                "Earned chain injected profile changes")
        require(before["depths"]["meadow"] >= depth, "Depth was not legitimately unlocked")
    earned = report.get("earned")
    require(type(earned) is int and earned >= 0 and earned == report.get("expected_reward"),
            "Persisted reward differs from the runtime reward calculation")
    require(settled["runs"] == before["runs"] + 1, "Run counter did not advance exactly once")
    require(settled["wins"] == before["wins"] + int(victory), "Synthetic/missing victory")
    require(settled["stardust"] == before["stardust"] + earned, "Reward not persisted exactly once")
    require(settled["shards"] == before["shards"] + (4 + depth if victory else 0),
            "Shard delta does not match actual settlement")
    depths = dict(before["depths"])
    if victory:
        depths["meadow"] = min(10, max(depths["meadow"], depth + 1))
    require(settled["depths"] == depths, "Depth advancement does not match natural outcome")
    # A genuinely absent first save uses {}, then apply_payload materializes all zero ranks.
    building_ids = set(settled["buildings"]) | set(before["buildings"])
    require(all(settled["buildings"].get(key, 0) == before["buildings"].get(key, 0)
                for key in building_ids) and settled["unlocked"] == before["unlocked"],
            "Settlement changed purchases")
    require(settled["total_loops"] == before["total_loops"] + report["loops"],
            "Loop total was not persisted")
    require(abs(settled["best_bloom"] - max(before["best_bloom"], report["max_bloom"])) < 1e-9,
            "Best bloom was not persisted")
    purchase = report["character_purchase"]
    wanted = json.loads(json.dumps(settled))
    if purchase.get("attempted"):
        require(mode == "earned" and purchase.get("requested") == "hua_ling",
                "Fixture made a purchase or unsupported purchase")
        require(purchase.get("succeeded") is True, "Real character purchase failed")
        require("hua_ling" not in wanted["unlocked"] and type(purchase.get("cost")) is int
                and 0 <= purchase["cost"] <= wanted["shards"], "Unfunded/repeated purchase")
        wanted["shards"] -= purchase["cost"]
        wanted["unlocked"].append("hua_ling")
    require(after == wanted, "Post-settlement profile changed outside the declared purchase")
    return after


def parse_record(output: str, prefix: str) -> dict:
    records = []
    for line in output.splitlines():
        require(not re.match(r"\s*(SCRIPT ERROR:|ERROR:|WARNING:|Parse Error:)", line),
                "Engine diagnostic in log")
        if line.startswith(prefix):
            record = json.loads(line[len(prefix):])
            require(isinstance(record, dict), "Non-object report")
            records.append(record)
    require(len(records) == 1, "Expected exactly one terminal record")
    return records[0]


def validate_readback(probe: dict, after: dict, mode: str) -> None:
    require(probe.get("ok") is True and probe.get("mode") == mode
            and probe.get("profile") == after, "Independent restart lost progress")
    require(probe.get("menu_checks") == {
        "meadow_depth": after["depths"]["meadow"],
        "crystal_available": after["wins"] > 0,
        "hua_ling_selectable": "hua_ling" in after["unlocked"],
    }, "Saved unlocks did not reach the real preparation menu on restart")


def verified_profile_file(user_root: Path, data_dir: str) -> Path:
    root = user_root.resolve()
    directory = Path(data_dir).resolve()
    require(root in directory.parents, "Engine escaped the isolated user root")
    path = directory / PROFILE_NAME
    require(not path.is_symlink() and path.is_file(), "Missing or linked profile file")
    return path


def command(godot: Path, snapshot: Path, options: dict) -> list[str]:
    return [str(godot), "--headless", "--fixed-fps", "60", "--debug", "--verbose",
            "--ignore-error-breaks", "--path", str(snapshot), "--script",
            str(snapshot / DRIVER), "--", json.dumps(options)]


def run_case(godot: Path, snapshot: Path, workspace: Path, reports: Path, mode: str,
             depth: int, seed: int, index: int, expected: dict | None) -> dict:
    user = workspace / "users" / ("earned" if mode == "earned" else f"fixture_{index}")
    env = isolated_environment(user, godot)
    options = {"mode": mode, "depth": depth, "seed": seed,
               "isolated_user_root": env["APPDATA"], "expected_profile": expected or {},
               "unlock_after": "hua_ling" if mode == "earned" else ""}
    folder = reports / f"case_{index:03d}_depth_{depth}"
    folder.mkdir()
    save_report(folder / "options.json", options)
    entry = {"index": index, "depth": depth, "seed": seed, "mode": mode,
             "technical_ok": False, "victory": False, "report_dir": str(folder)}
    started = time.monotonic()
    try:
        run_night(command(godot, snapshot, options), env, snapshot, folder / "run.log", RUN_SECONDS)
        result = parse_record((folder / "run.log").read_text(encoding="utf-8"), RESULT)
        save_report(folder / "result.json", result)
        after = validate_transition(result, mode, depth, expected)
        path = verified_profile_file(Path(env["APPDATA"]), result["user_data_dir"])
        require(json.loads(path.read_text(encoding="utf-8")) == after,
                "On-disk progress differs after application shutdown")
        # Preserve the exact file before a second, genuinely independent process loads it.
        (folder / "profile_after_run.json").write_bytes(path.read_bytes())
        probe_options = {**options, "readback_only": True, "expected_profile": after}
        run_night(command(godot, snapshot, probe_options), env, snapshot, folder / "restart.log", 45)
        probe = parse_record((folder / "restart.log").read_text(encoding="utf-8"), READBACK)
        validate_readback(probe, after, mode)
        probe_path = verified_profile_file(Path(env["APPDATA"]), probe["user_data_dir"])
        require(probe_path == path and json.loads(path.read_text(encoding="utf-8")) == after,
                "Restart read another profile or changed saved progress")
        save_report(folder / "restart.json", probe)
        entry.update(technical_ok=True, victory=result["victory"], outcome=result["reason"],
                     game_seconds=result["time"], profile_after=after,
                     profile_path=str(path), profile_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                     character_purchase=result["character_purchase"])
    except Exception as exc:
        entry["error"] = f"{type(exc).__name__}: {exc}"
    entry["wall_seconds"] = round(time.monotonic() - started, 3)
    save_report(folder / "summary.json", entry)
    return entry


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=("earned", "fixture"), default="earned")
    parser.add_argument("--runs", type=int, default=2, help="Earned attempts per bounded batch (1–2)")
    parser.add_argument("--depths", type=int, nargs="+", default=[2, 6], help="Fixture depths (1–2 cases)")
    parser.add_argument("--target-depth", type=int, default=10)
    parser.add_argument("--seed", type=int, default=1117)
    parser.add_argument("--resume", type=Path, help="Existing dedicated ledger.json, same frozen source")
    parser.add_argument("--source-ledger", type=Path,
                        help="Reuse only a prior ledger's frozen source; always create a fresh profile")
    parser.add_argument("--execute", action="store_true", help="Actually launch Godot after exclusive window ends")
    args = parser.parse_args(argv)
    require(1 <= args.runs <= 2 and 1 <= len(args.depths) <= 2, "Use one or two cases per batch")
    require(len(set(args.depths)) == len(args.depths) and all(1 <= d <= 10 for d in args.depths),
            "Invalid fixture depths")
    require(1 <= args.target_depth <= 10 and 1 <= args.seed <= 2147483000, "Invalid target or seed")
    require(not (args.resume and args.source_ledger), "Choose resume or source-ledger, not both")
    if not args.execute:
        print(json.dumps({"status": "offline_plan_only", "engine_started": False, "mode": args.mode,
                          "runs": args.runs, "fixture_depths": args.depths,
                          "target_depth": args.target_depth, "requires": "--execute after performance release"}))
        return 0
    godot = Path(os.environ.get("GODOT_BIN", ""))
    require(godot.is_file(), "Set GODOT_BIN to an explicit executable")
    require(not any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")),
            "Portable Godot bypasses isolated userdata")
    deadline = time.monotonic() + BATCH_SECONDS
    if args.resume:
        ledger_path = args.resume.resolve()
        ledger = json.loads(ledger_path.read_text(encoding="utf-8"))
        require(ledger.get("schema") == "lantern_progression_v1" and ledger.get("mode") == args.mode,
                "Not a compatible progression ledger; cannot mix earned and fixture histories")
        require(ledger.get("continuable") is True, "Previous technical failure requires investigation")
        reports = ledger_path.parent
        workspace, snapshot = Path(ledger["workspace"]), Path(ledger["snapshot"])
        imported = json.loads((reports / "source_manifest.json").read_text())
        require(tree_manifest(snapshot) == imported, "Frozen source changed")
    else:
        tag = time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}"
        reports = ROOT / "build/progression_reports" / tag
        reports.mkdir(parents=True)
        ledger_path = reports / "ledger.json"
        workspace = Path(tempfile.mkdtemp(prefix="lantern_progression_"))
        snapshot = workspace / "source"
        source_root = ROOT
        parent_fingerprint = None
        if args.source_ledger:
            parent_path = args.source_ledger.resolve()
            parent = json.loads(parent_path.read_text(encoding="utf-8"))
            require(parent.get("schema") == "lantern_progression_v1", "Invalid source ledger")
            source_root = Path(parent["snapshot"])
            parent_manifest = json.loads((parent_path.parent / "source_manifest.json").read_text())
            require(tree_manifest(source_root) == parent_manifest, "Parent frozen source changed")
            parent_fingerprint = fingerprint(parent_manifest)
        original = make_snapshot(source_root, snapshot)
        save_report(reports / "input_manifest.json", original)
        ledger = {"schema": "lantern_progression_v1", "mode": args.mode, "runs": [],
                  "workspace": str(workspace), "snapshot": str(snapshot), "continuable": False,
                  "input_fingerprint": fingerprint(original), "seed_base": args.seed,
                  "source_parent_fingerprint": parent_fingerprint,
                  "target_depth": args.target_depth, "earned_profile": None,
                  "fixture_is_earned_progress": False, "visual_approval": "not_evaluated",
                  "performance": "Headless fixed-60, not rendered FPS evidence"}
        save_report(ledger_path, ledger)
        env = isolated_environment(workspace / "import_user", godot)
        run_check("clean_import", [str(godot), "--headless", "--path", str(snapshot), "--import"],
                  env, snapshot, reports, timeout=120, structured=False)
        run_check("driver_check", [str(godot), "--headless", "--path", str(snapshot),
                  "--script", str(snapshot / DRIVER), "--check-only"],
                  env, snapshot, reports, timeout=30, structured=False)
        imported = tree_manifest(snapshot)
        ledger["import_changes"] = import_changes(original, imported)
        save_report(reports / "source_manifest.json", imported)
        ledger["continuable"] = True
        save_report(ledger_path, ledger)
    if args.mode == "earned" and ledger["runs"]:
        previous = ledger["runs"][-1]
        path = Path(previous["profile_path"])
        require(hashlib.sha256(path.read_bytes()).hexdigest() == previous["profile_sha256"],
                "Earned profile changed outside verified application runs")
    count = args.runs if args.mode == "earned" else len(args.depths)
    ledger.pop("batch_stop", None)
    for slot in range(count):
        # One run plus its independent restart must fit; never silently shorten a run limit.
        if deadline - time.monotonic() < RUN_SECONDS + 45:
            ledger["batch_stop"] = "insufficient_budget_for_full_run_and_restart"
            break
        index = len(ledger["runs"])
        expected = ledger["earned_profile"] if args.mode == "earned" else None
        depth = (min(ledger["target_depth"], expected["depths"]["meadow"] if expected else 1)
                 if args.mode == "earned" else args.depths[slot])
        ledger["continuable"] = False  # Interrupted runs cannot silently resume as if unplayed.
        save_report(ledger_path, ledger)
        entry = run_case(godot, snapshot, workspace, reports, args.mode, depth,
                         ledger["seed_base"] + index, index, expected)
        if tree_manifest(snapshot) != imported:
            entry.update(technical_ok=False, error="Frozen source changed during play")
        ledger["runs"].append(entry)
        ledger["continuable"] = entry["technical_ok"]
        if entry["technical_ok"] and args.mode == "earned":
            ledger["earned_profile"] = entry["profile_after"]
        ledger["natural_victory_depths"] = sorted({r["depth"] for r in ledger["runs"]
                                                  if r["technical_ok"] and r["victory"]})
        ledger["requested_milestones"] = [2, 6, 8, 10]
        ledger["milestone_coverage_complete"] = all(d in ledger["natural_victory_depths"]
                                                   for d in ledger["requested_milestones"])
        ledger["technical_ok"] = all(r["technical_ok"] for r in ledger["runs"])
        save_report(ledger_path, ledger)
        print(json.dumps({"ledger": str(ledger_path), "index": index, "depth": depth,
                          "technical_ok": entry["technical_ok"], "victory": entry["victory"]}), flush=True)
        if not entry["technical_ok"]:
            break
    print(json.dumps({"ledger": str(ledger_path), "technical_ok": ledger.get("technical_ok", False),
                      "milestone_coverage_complete": ledger.get("milestone_coverage_complete", False),
                      "mode": args.mode, "fixture_is_earned_progress": False}))
    return 0 if ledger.get("technical_ok") and "batch_stop" not in ledger else 1


if __name__ == "__main__":
    raise SystemExit(main())
