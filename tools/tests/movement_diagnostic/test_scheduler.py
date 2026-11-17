"""Offline failure-injection tests. Never imports or starts a Godot process."""
from __future__ import annotations

import copy
import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import run_diagnostic as runner


def snapshot(mode="count_only"):
    result = {"mode": mode, "span_usec": [0] * 27, "span_calls": [0] * 27,
              "counters": [0] * 21, "radius_calls": [0] * 8,
              "exclusive_wall_spans": True, "cpu_busy_time": False, "overhead_subtracted": False}
    if mode != "baseline":
        for actor in (0, 1):
            for segment in (0, 1, 4, 5, 6):
                result["span_calls"][segment * 3 + actor] = 2
            result["span_calls"][6 + actor] = result["span_calls"][9 + actor] = 3
            for counter, value in ((0, 2), (1, 1), (2, 3), (3, 1), (4, 1), (5, 1), (6, 3)):
                result["counters"][counter * 3 + actor] = value
    return result


class EvidenceTests(unittest.TestCase):
    def test_cache_reuse_rejects_changed_production_and_never_shares_cache(self):
        with tempfile.TemporaryDirectory() as directory:
            source, target = Path(directory) / "old", Path(directory) / "new"
            source.mkdir()
            target.mkdir()
            old_projects, new_projects = {}, {}
            for variant in runner.VARIANTS:
                old = source / "p" / runner.SHORT[variant]
                new = target / "p" / runner.SHORT[variant]
                for project in (old, new):
                    (project / "diagnostic").mkdir(parents=True)
                    (project / "production.gd").write_text("fixed", encoding="utf-8")
                (old / "diagnostic/bootstrap.gd").write_text("before", encoding="utf-8")
                (new / "diagnostic/bootstrap.gd").write_text("after", encoding="utf-8")
                (old / ".godot").mkdir()
                (old / ".godot/cache.bin").write_bytes(b"cache")
                old_projects[variant] = runner.inventory(old)
                new_projects[variant] = runner.inventory(new)
            runner.write(source / "spec.json", {"source_commit": runner.SOURCE,
                         "root": str(source.resolve()), "projects": old_projects})
            runner.write(source / "state.json", {"spec_sha256": runner.sha(source / "spec.json"),
                         "measurement_done": 0, "import_sidecars": {v: {} for v in runner.VARIANTS},
                         "completed": [{"stage": {"kind": "import", "variant": v, "timeout": 180},
                                        "files": {}} for v in runner.VARIANTS]})
            changed = copy.deepcopy(new_projects)
            changed["baseline"]["production.gd"] = "different"
            with self.assertRaisesRegex(ValueError, "Production/instrumentation"):
                runner.reuse_imports(target, source, changed)
            result = runner.reuse_imports(target, source, new_projects)
            self.assertFalse(result["shared_writable_cache"])
            (target / "p/b/.godot/cache.bin").write_bytes(b"changed copy")
            self.assertEqual((source / "p/b/.godot/cache.bin").read_bytes(), b"cache")

    def test_import_metadata_only_exempts_generated_uid(self):
        name = "ui/example.png.import"
        original = (b'[remap]\nuid="uid://abc"\npath="res://.godot/imported/example.ctex"\n'
                    b'[deps]\nsource_file="res://ui/example.png"\n'
                    b'dest_files=["res://.godot/imported/example.ctex"]\n'
                    b'[params]\nmipmaps/generate=false\n')
        normalized = original.replace(b'uid="uid://abc"', b'uid="<generated>"')
        expected = {"ui/example.png": "fixed-png-hash"}
        templates = {name: {"png_sha256": "fixed-png-hash", "source_file": "res://ui/example.png",
                           "normalized_import_sha256": hashlib.sha256(normalized).hexdigest()}}
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "example.png.import"
            for uid in (b"abc", b"def456"):
                path.write_bytes(original.replace(b"uid://abc", b"uid://" + uid))
                runner.validate_generated_import(path, name, expected, templates)
            for data in (original.replace(b"false", b"true"),
                         original.replace(b"source_file=", b"changed_source_file="),
                         original.replace(b"res://.godot/imported/", b"res://outside/"),
                         original + b'uid="uid://another"\n'):
                path.write_bytes(data)
                with self.assertRaises(ValueError):
                    runner.validate_generated_import(path, name, expected, templates)
            path.write_bytes(original)
            with self.assertRaisesRegex(ValueError, "frozen PNG"):
                runner.validate_generated_import(path, name, {"ui/example.png": "changed"}, templates)
            with self.assertRaisesRegex(ValueError, "Unknown"):
                runner.validate_generated_import(path, "ui/unknown.png.import", expected, templates)

    def test_valid_instrumentation(self):
        for mode in runner.VARIANTS:
            runner.counters(snapshot(mode), mode, measured=True)

    def test_reject_missing_span_exit(self):
        value = snapshot()
        value["span_calls"][9] -= 1
        with self.assertRaisesRegex(ValueError, "Native"):
            runner.counters(value, "count_only", measured=True)

    def test_reject_count_only_clock_and_baseline_hook(self):
        for mode in ("baseline", "count_only"):
            value = snapshot(mode)
            value["span_usec"][0] = 1
            with self.assertRaises(ValueError):
                runner.counters(value, mode, measured=True)

    def test_external_radius_allowed_only_in_behavior_fixture(self):
        value = snapshot()
        value["radius_calls"][7] = 1
        runner.counters(value, "count_only", measured=False)
        with self.assertRaisesRegex(ValueError, "attribution"):
            runner.counters(value, "count_only", measured=True)

    def test_reject_missing_partition_and_negative_time(self):
        for key, index, replacement in (("counters", 12, 0), ("span_usec", 0, -1),
                                        ("span_calls", 0, True), ("radius_calls", 0, 0.5)):
            value = snapshot("timed")
            value[key][index] = replacement
            with self.assertRaises(ValueError):
                runner.counters(value, "timed", measured=True)

    def test_reject_cpu_or_subtracted_interpretation(self):
        for key in ("cpu_busy_time", "overhead_subtracted"):
            value = snapshot()
            value[key] = True
            with self.assertRaisesRegex(ValueError, "interpretation"):
                runner.counters(value, "count_only", measured=False)

    def test_reject_missing_duplicate_stale_or_failed_shutdown(self):
        start = 'MOVEMENT_PREFLIGHT_STARTED {"nonce":"abc"}\n'
        end = 'MOVEMENT_PREFLIGHT_SHUTDOWN {"nonce":"abc","ok":true}\n'
        runner.markers(start + end, "MOVEMENT_PREFLIGHT_", "abc", ("STARTED", "SHUTDOWN"))
        for log in (start, start + end + end, start + end.replace("abc", "stale"),
                    start + end.replace("true", "false"), start + end + "WARNING: leaked\n"):
            with self.assertRaises(ValueError):
                runner.markers(log, "MOVEMENT_PREFLIGHT_", "abc", ("STARTED", "SHUTDOWN"))

    def test_path_gate_rejects_long_shader_hash_directory(self):
        self.assertTrue(runner.path_precheck(Path("E:/ld"))["ok"])
        with self.assertRaisesRegex(ValueError, "240"):
            runner.path_precheck(Path("E:/" + "long_" * 30))

    def test_schedule_has_no_extra_performance_samples(self):
        self.assertEqual(runner.ORDER, ("baseline", "count_only", "timed", "count_only",
                                       "timed", "baseline", "timed", "baseline", "count_only"))
        self.assertEqual(len([s for s in runner.stages() if s["kind"] == "behavior"]), 8)
        self.assertEqual(runner.stages()[-1]["kind"], "compare")

    def test_status_is_engine_free(self):
        with patch("sys.argv", ["scheduler", "--root", "E:/ld"]), \
             patch.object(runner, "next_stage", side_effect=AssertionError("engine forbidden")), \
             patch("builtins.print"):
            runner.main()

    def test_measurement_rejects_wrong_context_raw_or_population(self):
        options = {"nonce": "abc", "diagnostic_variant": "count_only",
                   "runtime_resource_sha256": {}, "screenshot_path": "unused.png"}
        request = {"options": options, "user_root": str(Path("E:/ld/r01/a").resolve())}
        log = '\n'.join('MOVEMENT_DIAGNOSTIC_' + marker +
                        ' {"nonce":"abc","ok":true}' for marker in ("STARTED", "RESULT", "SHUTDOWN"))
        settings = {"application/run/main_scene": '"' + runner.OBSERVER + '"'}
        report = {"ok": True, "nonce": "abc", "source_commit": runner.SOURCE,
                  "debug_build": True, "editor_feature": True,
                  "build_context": "diagnostic_editor_executable_external_override",
                  "case": "stress_180_fixture", "artificial_fixture": True, "seed": 1117,
                  "resolution": [1280, 720], "renderer": "gl_compatibility",
                  "driver": "opengl3_angle", "audio_driver": "Dummy", "vsync": 0, "max_fps": 0,
                  "warmup_requested_seconds": 10, "warmup_actual_seconds": 10.1,
                  "sample_requested_seconds": 20, "sample_actual_seconds": 20.1,
                  "sample_frames": 120,
                  "raw": {k: [1] * 120 for k in ("frame_ms", "draw_calls", "objects", "render_cpu_ms",
                                               "render_gpu_ms", "probe_ms")},
                  "end_run_state": {"page": "hud"}, "initial_pool": runner.POOL,
                  "population_samples_4hz": [{"active_enemies": 180, "pool": runner.POOL}],
                  "integrity": {"exe_sha256": runner.RUNTIME_SHA,
                                "exe_path": str(runner.RUNTIME_ENGINE),
                                "user_data_dir": request["user_root"] + "/Godot",
                                "entry_scene": runner.OBSERVER, "current_scene": runner.OBSERVER,
                                "runtime_resource_sha256": {},
                                "autoloads": {"autoload/" + n: True for n in runner.AUTOLOADS},
                                "initial_profile": {"unlocked": ["ah_ying"],
                                                    "depths": {"meadow": 1, "crystal": 1}},
                                "settings": settings, "effective_settings": settings},
                  "diagnostic_physics_steps": 1200, "movement_diagnostics": snapshot()}
        with patch.object(runner, "png_size"):
            runner.validate_measurement(report, request, log)
            for field, replacement in (("debug_build", False), ("seed", 5), ("vsync", 1),
                                       ("initial_pool", {}), ("sample_actual_seconds", 19)):
                altered = copy.deepcopy(report)
                altered[field] = replacement
                with self.subTest(field=field), self.assertRaises(ValueError):
                    runner.validate_measurement(altered, request, log)
            for replacement in ([], [float("nan")] * 120, [-1] * 120):
                altered = copy.deepcopy(report)
                altered["raw"]["frame_ms"] = replacement
                with self.assertRaises(ValueError):
                    runner.validate_measurement(altered, request, log)
            altered = copy.deepcopy(report)
            altered["integrity"]["exe_sha256"] = runner.ENGINE_SHA
            with self.assertRaisesRegex(ValueError, "actual engine"):
                runner.validate_measurement(altered, request, log)

    def test_fixed_state_comparison_preserves_pixel_mismatch_artifacts(self):
        # Real visual_compare, tiny synthetic PNGs: alpha-only changes cannot pass.
        from PIL import Image
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            ref, actual = root / "a.png", root / "b.png"
            Image.new("RGBA", (8, 8), (1, 2, 3, 255)).save(ref)
            Image.new("RGBA", (8, 8), (1, 2, 3, 254)).save(actual)
            visual = runner.module(runner.ROOT / "tools/visual_compare.py", "test_movement_visual")
            report, first, second, mask = visual.compare(ref, actual,
                {"thresholds": {"pixel_tolerance": 0, "max_changed_fraction": 0}}, False, False)
            visual.write_evidence(root / "out", report, first, second, mask)
            self.assertEqual(report["classification"], "mismatch")
            self.assertEqual(report["unmasked_coverage"], 1)
            self.assertTrue((root / "out/difference.png").is_file())
            self.assertTrue((root / "out/overlay.png").is_file())

    def test_failed_stage_cannot_be_retried(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            state = {"status": "ready", "preflight_done": 14, "measurement_done": 0,
                     "completed": []}
            runner.write(root / "state.json", state)
            runner.write(root / "spec.json", {})
            with patch.object(runner, "verify"), patch.object(runner, "compare_preflight",
                    side_effect=ValueError("injected pixel mismatch")) as compare:
                with self.assertRaisesRegex(ValueError, "pixel mismatch"):
                    runner.next_stage(root, False)
                self.assertEqual(runner.read(root / "state.json")["status"], "fail_stopped")
                with self.assertRaisesRegex(ValueError, "cannot resume"):
                    runner.next_stage(root, False)
                self.assertEqual(compare.call_count, 1)

    def test_measurement_cannot_skip_preflight(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runner.write(root / "state.json", {"status": "ready", "preflight_done": 0,
                                              "measurement_done": 0, "completed": []})
            runner.write(root / "spec.json", {})
            with patch.object(runner, "verify"), patch.object(runner, "module",
                    side_effect=AssertionError("engine forbidden")):
                with self.assertRaisesRegex(ValueError, "Preflight not complete"):
                    runner.next_stage(root, True)

    def test_abandoned_execution_lock_is_not_reclaimed(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "execution.lock").write_text("123", encoding="utf-8")
            with self.assertRaises(FileExistsError):
                runner.next_stage(root, False)
            self.assertEqual((root / "execution.lock").read_text(), "123")

    def test_tenth_sample_is_rejected_before_launch(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runner.write(root / "state.json", {"status": "ready", "preflight_done": 15,
                                              "measurement_done": 9, "completed": []})
            runner.write(root / "spec.json", {})
            with patch.object(runner, "verify"), patch.object(runner, "module",
                    side_effect=AssertionError("engine forbidden")):
                with self.assertRaisesRegex(ValueError, "Nine-run"):
                    runner.next_stage(root, True)


if __name__ == "__main__":
    unittest.main()
