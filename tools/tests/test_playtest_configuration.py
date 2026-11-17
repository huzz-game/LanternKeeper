"""Short real-app QA configuration probes; never completes or certifies a night."""
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from release_gate import isolated_environment, make_snapshot, run_check, tree_manifest
from playtest_nights import parse_log

GODOT = os.environ.get("GODOT_BIN")
REPORTS = ROOT / "build/reports/qa_runner_configuration_20261117"


@unittest.skipUnless(GODOT, "Set GODOT_BIN to run short real-app configuration probes")
class PlaytestConfigurationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory(prefix="night_configuration_")
        cls.addClassCleanup(cls.temp.cleanup)
        cls.workspace = Path(cls.temp.name)
        cls.source = cls.workspace / "source"
        manifest = make_snapshot(ROOT, cls.source)
        REPORTS.mkdir(parents=True, exist_ok=True)
        (REPORTS / "input_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        (REPORTS / "input_fingerprint.txt").write_text(hashlib.sha256(
            json.dumps(manifest, sort_keys=True).encode()).hexdigest(), encoding="utf-8")
        env = isolated_environment(cls.workspace / "import", Path(GODOT))
        run_check("config_import", [GODOT, "--headless", "--path", str(cls.source), "--import"],
                  env, cls.source, REPORTS, timeout=120, structured=False)
        run_check("config_driver_check", [GODOT, "--headless", "--path", str(cls.source),
                  "--script", str(cls.source / "tools/playtest_nights.gd"), "--check-only"],
                  env, cls.source, REPORTS, timeout=30, structured=False)
        cls.imported = tree_manifest(cls.source)

    def probe_configuration(self, name, character, map_id, seed, fixture=True,
                            expected_failure=None, omit_isolation=False):
        env = isolated_environment(self.workspace / name, Path(GODOT))
        options = {"character": character, "map": map_id, "seed": seed,
                   "unlock_fixture": fixture, "configuration_probe": True,
                   "isolated_user_root": env["APPDATA"] if not omit_isolation else ""}
        args = [GODOT, "--headless", "--fixed-fps", "60", "--path", str(self.source),
                "--script", str(self.source / "tools/playtest_nights.gd"), "--", json.dumps(options)]
        if expected_failure:
            with self.assertRaises(RuntimeError):
                run_check(name, args, env, self.source, REPORTS, timeout=30, structured=False)
        else:
            run_check(name, args, env, self.source, REPORTS, timeout=30, structured=False)
        output = (REPORTS / (name + ".log")).read_text(encoding="utf-8")
        result, _, diagnostics = parse_log(output)
        self.assertFalse(diagnostics)
        self.assertEqual(tree_manifest(self.source), self.imported)
        if expected_failure:
            self.assertFalse(result["completed"])
            self.assertEqual(result["reason"], expected_failure)
            return
        self.assertIsNone(result, "A configuration probe must not claim a completed natural night")
        records = [json.loads(line.split(" ", 1)[1]) for line in output.splitlines()
                   if line.startswith("NIGHT_PLAYTEST_CONFIG_RESULT ")]
        self.assertEqual(len(records), 1)
        config = records[0]
        self.assertTrue(config["ok"])
        self.assertEqual((config["hero"], config["map"], config["seed"], config["depth"]),
                         (character, map_id, seed, 1))
        self.assertEqual(config["unlock_fixture"], fixture)
        user_dir = Path(config["user_data_dir"]).resolve()
        self.assertTrue(user_dir.is_relative_to(Path(env["APPDATA"]).resolve()))
        initial = config["initial_state"]
        self.assertEqual(initial["health"], initial["max_health"])
        self.assertEqual(initial["fuel"], initial["max_fuel"])
        self.assertEqual((initial["level"], initial["xp"], initial["elapsed"]), (1, 0, 0))
        self.assertFalse(initial["wicks"])
        self.assertEqual(list(initial["arts"].values()), [1])
        self.assertTrue(all(rank == 0 for rank in initial["buildings"].values()))
        changes = config["profile_changes"]
        expected = ({"unlocked"} if character != "ah_ying" else set())
        if map_id == "crystal":
            expected |= {"wins", "runs"}
        self.assertEqual(set(changes), expected)
        for key in ("wins", "runs"):
            if key in changes:
                self.assertEqual(changes[key], {"before": 0, "after": 1})
        if "unlocked" in changes:
            self.assertEqual(changes["unlocked"],
                             {"before": ["ah_ying"], "after": ["ah_ying", character]})

    def test_original_fresh_ah_ying_meadow(self):
        self.probe_configuration("original", "ah_ying", "meadow", 1117, fixture=False)

    def test_four_authorized_configurations(self):
        for hero, map_id, seed in [("ah_ying", "crystal", 1217),
                                  ("hua_ling", "meadow", 1218),
                                  ("xing_chuan", "crystal", 1219),
                                  ("tong_hu", "crystal", 1220)]:
            with self.subTest(hero=hero, map=map_id):
                self.probe_configuration("case_" + str(seed), hero, map_id, seed)

    def test_nondefault_configuration_requires_explicit_fixture(self):
        self.probe_configuration("no_fixture", "hua_ling", "meadow", 1218, fixture=False,
                                 expected_failure="explicit_unlock_fixture_required")

    def test_fixture_requires_matching_isolated_user_root(self):
        self.probe_configuration("no_isolation", "hua_ling", "meadow", 1218,
                                 expected_failure="isolated_user_root_required_for_fixture",
                                 omit_isolation=True)

    def test_reused_unlock_profile_is_rejected(self):
        self.probe_configuration("reuse", "ah_ying", "crystal", 1217)
        self.probe_configuration("reuse", "ah_ying", "crystal", 1217,
                                 expected_failure="profile_not_fresh")


if __name__ == "__main__":
    unittest.main()
