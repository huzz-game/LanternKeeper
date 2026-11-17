"""Independent crystal validators; frozen meadow helpers are imported, never patched."""
from __future__ import annotations

import copy
import hashlib
import json
import math
from pathlib import Path
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/tests/progression"))
import verify_progression as old

require = old.require
DRIVER = "tools/tests/crystal_progression/crystal_driver.gd"
SEEDS = tuple(range(1127, 1137))


def validate_transition(report: dict, depth: int, before: dict) -> dict:
    require(1 <= depth <= 10 and report.get("seed") == SEEDS[depth - 1], "Wrong seed/depth")
    require(report.get("mode") == "earned" and report.get("depth") == depth
            and report.get("map") == "crystal" and report.get("hero") == "ah_ying",
            "Wrong mode, map, hero or depth")
    require(report.get("completed") is True and report.get("settled") is True
            and report.get("returned_to_menu") is True, "Incomplete natural settlement")
    require(report.get("reason") in ("victory", "defeat"), "Non-natural terminal reason")
    victory = report["reason"] == "victory"
    require(report.get("victory") is victory and report.get("revives") == 0,
            "Victory mismatch or revive")
    require(not victory or report.get("bosses_defeated", 0) >= 1, "No natural Boss defeat")
    require(report.get("unlock_fixture") is False
            and report.get("fixture_is_earned_progress") is False
            and report.get("earned_progress_chain") is True, "Fixture provenance")
    require(report.get("loaded_profile") == before and report.get("profile_at_start") == before
            and report.get("profile_changes") == {}, "Parent/previous profile injection")
    require(before["depths"] == {"meadow": 10, "crystal": depth}, "Unearned crystal depth")
    require(before["runs"] == 9 + depth and before["wins"] == 9 + depth,
            "Incorrect parent-relative counter baseline")
    require(report.get("character_purchase") == {"requested": "", "attempted": False},
            "Unexpected purchase")
    earned, loops, bloom = report.get("earned"), report.get("loops"), report.get("max_bloom")
    require(type(earned) is int and earned >= 0 and earned == report.get("expected_reward"),
            "Reward differs from runtime calculation")
    require(type(loops) is int and loops >= 0 and isinstance(bloom, (int, float))
            and math.isfinite(bloom) and 0 <= bloom <= 1, "Invalid loop/bloom result")
    wanted = copy.deepcopy(before)
    wanted["runs"] += 1
    wanted["wins"] += int(victory)
    wanted["stardust"] += earned
    wanted["total_loops"] += loops
    wanted["best_bloom"] = max(before["best_bloom"], bloom)
    wanted["best_bloom_ratio_per_map"]["crystal"] = max(
        before["best_bloom_ratio_per_map"]["crystal"], bloom)
    if victory:
        wanted["shards"] += 4 + depth
        wanted["depths"]["crystal"] = min(10, depth + 1)
    for field, suffix in (("final_arts", ""), ("final_awakened", "_awaken")):
        values = report.get(field)
        require(isinstance(values, list) and all(isinstance(v, str) for v in values)
                and len(values) == len(set(values)), "Invalid final art inventory")
        for value in values:
            if value + suffix not in wanted["discoveries"]:
                wanted["discoveries"].append(value + suffix)
    require(report.get("profile_after_settlement") == wanted
            and report.get("profile_after") == wanted,
            "Persistent payload differs from complete natural settlement")
    return wanted


def validate_readback(probe: dict, after: dict) -> None:
    require(probe.get("ok") is True and probe.get("mode") == "earned"
            and probe.get("profile") == after, "Independent restart lost full profile")
    require(probe.get("menu_checks") == {
        "crystal_depth": after["depths"]["crystal"], "crystal_available": True,
        "hua_ling_selectable": "hua_ling" in after["unlocked"],
    }, "Real crystal/hero menu readback failed")


def command(godot: Path, snapshot: Path, options: dict) -> list[str]:
    return [str(godot), "--headless", "--fixed-fps", "60", "--debug", "--verbose",
            "--ignore-error-breaks", "--path", str(snapshot), "--script",
            str(snapshot / DRIVER), "--", json.dumps(options)]


def run_case(godot: Path, ledger: dict, reports: Path, index: int) -> dict:
    snapshot, workspace = Path(ledger["snapshot"]), Path(ledger["workspace"])
    depth, seed = index + 1, SEEDS[index]
    env = old.isolated_environment(workspace / "users/earned", godot)
    options = {"mode": "earned", "depth": depth, "seed": seed, "unlock_after": "",
               "isolated_user_root": env["APPDATA"],
               "expected_profile": ledger["earned_profile"]}
    folder = reports / f"case_{index:03d}_depth_{depth}"
    folder.mkdir()
    old.save_report(folder / "options.json", options)
    entry = {"index": index, "depth": depth, "seed": seed, "map": "crystal",
             "technical_ok": False, "victory": False, "report_dir": str(folder)}
    started = time.monotonic()
    try:
        old.run_night(command(godot, snapshot, options), env, snapshot,
                      folder / "run.log", 150)
        result = old.parse_record((folder / "run.log").read_text(encoding="utf-8"), old.RESULT)
        old.save_report(folder / "result.json", result)
        after = validate_transition(result, depth, ledger["earned_profile"])
        path = old.verified_profile_file(Path(env["APPDATA"]), result["user_data_dir"])
        require(path.resolve() == Path(ledger["profile_path"]).resolve(), "Wrong child save path")
        require(json.loads(path.read_text(encoding="utf-8")) == after, "Saved payload mismatch")
        (folder / "profile_after_run.json").write_bytes(path.read_bytes())
        probe_options = {**options, "readback_only": True, "expected_profile": after}
        old.run_night(command(godot, snapshot, probe_options), env, snapshot,
                      folder / "restart.log", 45)
        probe = old.parse_record((folder / "restart.log").read_text(encoding="utf-8"), old.READBACK)
        old.save_report(folder / "restart.json", probe)
        validate_readback(probe, after)
        require(old.verified_profile_file(Path(env["APPDATA"]), probe["user_data_dir"]) == path
                and json.loads(path.read_text(encoding="utf-8")) == after,
                "Restart changed save or used another profile")
        entry.update(technical_ok=True, victory=result["victory"], outcome=result["reason"],
                     game_seconds=result["time"], profile_after=after, profile_path=str(path),
                     profile_sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    except Exception as error:
        entry["error"] = f"{type(error).__name__}: {error}"
    entry["wall_seconds"] = round(time.monotonic() - started, 3)
    old.save_report(folder / "summary.json", entry)
    return entry
