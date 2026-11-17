"""Offline telemetry arithmetic tests in disposable projects, without gameplay."""
import json
import re
import subprocess
from pathlib import Path
import unittest
from tools.tests import test_dispatcher_lifecycle as lifecycle

HELPER = Path(__file__).resolve().parents[1] / "playtest_observation.gd"


@unittest.skipUnless(lifecycle.GODOT, "Set GODOT_BIN to run isolated telemetry tests")
class PlaytestObservationTests(unittest.TestCase):
    setUp = lifecycle.DispatcherLifecycleTests.setUp
    write = lifecycle.DispatcherLifecycleTests.write
    run_operation = lifecycle.DispatcherLifecycleTests.run_operation

    def evaluate(self, code):
        self.write("observation.gd", HELPER.read_text(encoding="utf-8"))
        result, _ = self.run_operation("run_gdscript", {"code":
            'var script: GDScript = load("res://observation.gd")\n'
            'var observer: RefCounted = script.new()\n' + code})
        return next(json.loads(line)["result"] for line in result.stdout.splitlines()
                    if line.startswith("{") and '"result_type"' in line)

    def test_helper_is_clean_with_actual_debug_runtime_flags(self):
        self.write("observation.gd", HELPER.read_text(encoding="utf-8"))
        self.write("debug_probe.gd", 'extends SceneTree\n'
                   'const OBSERVER: GDScript = preload("res://observation.gd")\n'
                   'func _init() -> void:\n'
                   '\tvar observer: RefCounted = OBSERVER.new()\n'
                   '\tobserver.call("reset", Vector2.ZERO, 0, 0.0)\n'
                   '\tprint(JSON.stringify(observer.call("snapshot", 1000000, 1.0)))\n'
                   '\tquit()\n')
        result = subprocess.run([lifecycle.GODOT, "--headless", "--fixed-fps", "60",
                                 "--debug", "--verbose", "--ignore-error-breaks",
                                 "--path", str(self.project), "--script", "res://debug_probe.gd"],
                                cwd=self.project, env=self.env, capture_output=True,
                                text=True, encoding="utf-8", timeout=25)
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode, 0, output)
        self.assertIsNone(re.search(r"(?m)^(SCRIPT ERROR:|ERROR:|WARNING:)", output), output)
        self.assertNotIn("Leaked instance:", output)

    def test_closed_path_is_not_mistaken_for_stationary_motion(self):
        value = self.evaluate('''observer.call("reset", Vector2.ZERO, 1000000, 0.0)
observer.call("record_frame", Vector2(3, 4), 7, Vector2(10, 0), true)
observer.call("record_frame", Vector2.ZERO, 7, Vector2(13, 4), false)
var first: Dictionary = observer.call("snapshot", 3000000, 15.0)
var second: Dictionary = observer.call("snapshot", 4000000, 20.0)
return [first, second]''')
        first, second = value
        self.assertEqual(first["hero_net_displacement"], [0, 0])
        self.assertEqual(first["hero_sampled_path_distance"], 10)
        self.assertEqual(first["boss_net_displacement"], [3, 4])
        self.assertEqual(first["boss_sampled_path_distance"], 5)
        self.assertEqual(first["sampled_frames"], 2)
        self.assertEqual(first["hero_blocked_frames"], 1)
        self.assertEqual((first["window_wall_seconds"], first["window_game_seconds"]), (2, 15))
        self.assertTrue(first["boss_identity_changed_within_window"])
        self.assertEqual(second["hero_sampled_path_distance"], 0)
        self.assertEqual(second["boss_sampled_path_distance"], 0)
        self.assertEqual(second["sampled_frames"], 0)
        self.assertFalse(second["boss_identity_changed_within_window"])

    def test_new_or_missing_boss_does_not_invent_long_distance_motion(self):
        value = self.evaluate('''observer.call("reset", Vector2.ZERO, 0, 0.0)
observer.call("record_frame", Vector2.ZERO, 7, Vector2(10, 0), false)
observer.call("record_frame", Vector2.ZERO, 8, Vector2(1000, 0), false)
var replaced: Dictionary = observer.call("snapshot", 1000000, 15.0)
observer.call("record_frame", Vector2.ZERO, 0, Vector2.ZERO, false)
var missing: Dictionary = observer.call("snapshot", 2000000, 30.0)
return [replaced, missing]''')
        self.assertEqual(value[0]["boss_sampled_path_distance"], 0)
        self.assertEqual(value[0]["boss_net_displacement"], [0, 0])
        self.assertEqual(value[0]["boss_instance_id"], 8)
        self.assertIsNone(value[1]["boss_position"])
        self.assertIsNone(value[1]["boss_net_displacement"])
        self.assertIsNone(value[1]["boss_sampled_path_distance"])

    def test_target_counts_are_scoped_and_preserve_input_values(self):
        value = self.evaluate('''var positions: Array[Vector2] = [Vector2(3, 4), Vector2(0, 2), Vector2(9, 0)]
var before: Array[Vector2] = positions.duplicate()
var populated: Dictionary = observer.call("describe_targets", Vector2.ZERO, positions, 5.0, 7, Vector2(9, 0))
var empty: Array[Vector2] = []
var absent: Dictionary = observer.call("describe_targets", Vector2.ZERO, empty, 5.0, 0, Vector2.ZERO)
return {"populated": populated, "absent": absent, "unchanged": positions == before}''')
        self.assertTrue(value["unchanged"])
        populated = value["populated"]
        self.assertEqual(populated["alive_enemy_count"], 3)
        self.assertEqual(populated["alive_enemies_within_effective_radius"], 1)
        self.assertEqual(populated["nearest_alive_enemy_distance"], 2)
        self.assertEqual(populated["hero_boss_distance"], 9)
        self.assertFalse(populated["boss_within_effective_radius"])
        self.assertEqual(populated["enemies_closer_than_boss"], 2)
        self.assertIsNone(value["absent"]["nearest_alive_enemy_distance"])
        self.assertIsNone(value["absent"]["hero_boss_distance"])


if __name__ == "__main__":
    unittest.main()
