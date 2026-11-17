"""Offline fixtures only: package bytes are fake and no executable is launched."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
import zipfile

import prepare_probe as probe


class ProbeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="release_probe_offline_")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.package = self.root / "delivery"
        self.package.mkdir()
        self.exe = self.package / "LanternKeeper.exe"
        self.exe.write_bytes(b"offline unit fixture, not an executable")
        (self.package / "libEGL.dll").write_bytes(b"offline dependency")
        self.archive = self.root / "delivery.zip"
        self.make_archive()
        self.contract = {
            "protocol": probe.PROTOCOL, "delivery_zip": str(self.archive),
            "zip_sha256": probe.sha(self.archive), "zip_prefix": "LanternKeeper/",
            "exe_sha256": probe.sha(self.exe), "source_commit": "a" * 40,
            "stress_pool": {"resident_enemies": 184, "active_indices": list(range(183, 3, -1)),
                            "first_pool_index": 0, "first_active_index": 183}}

    def make_archive(self):
        with zipfile.ZipFile(self.archive, "w") as archive:
            for path in self.package.rglob("*"):
                if path.is_file():
                    archive.write(path, "LanternKeeper/" + path.relative_to(self.package).as_posix())

    def prepare(self, case="normal_new_game"):
        return probe.prepare(self.package, self.exe.name, self.root / "isolated",
                             self.contract, case)

    def evidence(self, request):
        options = request["options"]
        integrity = {"exe_sha256": probe.sha(self.exe), "exe_path": request["argv"][0],
                     "runtime_resource_sha256": self.contract.get("runtime_resource_sha256", {}),
                     "entry_scene": request["main_scene"], "current_scene": request["main_scene"],
                     "user_data_dir": str(Path(request["user_root"]) / "fresh"),
                     "autoloads": {"autoload/" + key: True for key in probe.AUTOLOADS},
                     "initial_profile": {"runs": 0, "wins": 0, "stardust": 0, "shards": 0,
                                         "unlocked": ["ah_ying"],
                                         "depths": {"meadow": 1, "crystal": 1}}}
        for key in ("settings", "effective_settings"):
            integrity[key] = dict({"test": "1"}, **{
                "application/run/main_scene": json.dumps(request["main_scene"], ensure_ascii=False)})
        report = {"ok": True, "failures": [], "nonce": options["nonce"], "case": options["case"],
                  "seed": 1117, "artificial_fixture": options["case"] == "stress_180_fixture",
                  "debug_build": False, "editor_feature": False,
                  "build_context": "release_original_exe_external_override",
                  "source_commit": self.contract["source_commit"], "integrity": integrity,
                  "sample_frames": 150, "resolution": [1280, 720], "renderer": "gl_compatibility",
                  "draw_calls": {"mean": 100}, "vsync": 0, "max_fps": 0, "audio_driver": "Dummy",
                  "end_run_state": {"page": "hud"}, "warmup_requested_seconds": 2.0,
                  "warmup_actual_seconds": 2.01,
                  "sample_requested_seconds": 5.0, "sample_actual_seconds": 5.01,
                  "raw": {key: [33.4] * 150 for key in
                          ("frame_ms", "draw_calls", "objects", "render_cpu_ms", "render_gpu_ms", "probe_ms")},
                  "initial_pool": self.contract["stress_pool"],
                  "population_samples_4hz": [{"active_enemies": 180, "pool": self.contract["stress_pool"]}]}
        marker = json.dumps({"nonce": options["nonce"], "case": options["case"], "ok": True})
        logs = "\n".join(prefix + marker for prefix in
                         ("RELEASE_PROFILE_STARTED ", "RELEASE_PROFILE_RESULT ", "RELEASE_PROFILE_SHUTDOWN "))
        Path(options["screenshot_path"]).write_bytes(
            b"\x89PNG\r\n\x1a\n" + b"\0" * 8 + (1280).to_bytes(4, "big") + (720).to_bytes(4, "big"))
        return report, logs

    def validate(self, request, report, logs):
        return probe.validate_evidence(request, report, logs, exit_code=0, elapsed_seconds=10)

    def test_preparation_preserves_delivery_and_has_no_engine_action(self):
        before = probe.manifest(self.package)
        request = self.prepare()
        self.assertFalse(request["engine_started"])
        self.assertFalse(request["runtime_validated"])
        self.assertEqual(request["timeout_seconds"], 30)
        self.assertEqual(request["options"]["sample_seconds"], 5)
        self.assertEqual(probe.manifest(self.package), before)
        self.assertEqual(set(request["prepared_manifest"]) - set(before), {"override.cfg"})
        self.assertNotIn("--script", request["argv"])
        self.assertNotIn("--path", request["argv"])
        self.assertTrue(Path(request["main_scene"]).is_absolute())

    def test_rejects_wrong_exe_contract_or_preexisting_override(self):
        wrong = copy.deepcopy(self.contract); wrong["exe_sha256"] = "0" * 64
        with self.assertRaises(ValueError):
            probe.prepare(self.package, self.exe.name, self.root / "wrong", wrong, probe.CASES[0])
        (self.package / "override.cfg").write_text("[application]")
        with self.assertRaises(ValueError):
            self.prepare()

    def test_rejects_missing_protocol_zip_or_source_identity(self):
        for key in ("protocol", "delivery_zip", "source_commit"):
            value = copy.deepcopy(self.contract); value.pop(key)
            with self.subTest(key=key), self.assertRaises(ValueError):
                probe.validate_contract(value, probe.sha(self.exe))

    def test_complete_synthetic_evidence_passes_but_visual_review_remains(self):
        request = self.prepare(); report, logs = self.evidence(request)
        result = self.validate(request, report, logs)
        self.assertTrue(result["ok"])
        self.assertTrue(result["visual_review_pending"])
        self.assertEqual(result["supplemental_resource_hash_count"], 0)
        self.assertIn("no independent", result["settings_evidence"])
        self.assertNotIn("settings_diff", result)

    def test_stale_missing_or_duplicate_markers_fail(self):
        request = self.prepare(); report, logs = self.evidence(request)
        for changed in (logs.replace(request["options"]["nonce"], "old"),
                        logs.splitlines()[0], logs + "\n" + logs):
            with self.assertRaises(ValueError):
                self.validate(request, report, changed)

    def test_settings_are_observations_but_entry_and_package_are_gated(self):
        request = self.prepare(); report, logs = self.evidence(request)
        report["integrity"]["effective_settings"]["test"] = "2"
        self.assertTrue(self.validate(request, report, logs)["ok"])
        report["integrity"]["effective_settings"]["application/run/main_scene"] = '"wrong"'
        with self.assertRaises(ValueError):
            self.validate(request, report, logs)
        report["integrity"]["effective_settings"]["application/run/main_scene"] = json.dumps(request["main_scene"])
        Path(request["argv"][0]).write_bytes(b"modified")
        with self.assertRaises(ValueError):
            self.validate(request, report, logs)

    def test_debug_build_raw_gap_and_save_leak_fail(self):
        request = self.prepare(); original, logs = self.evidence(request)
        variants = []
        value = copy.deepcopy(original); value["debug_build"] = True; variants.append(value)
        value = copy.deepcopy(original); value["editor_feature"] = True; variants.append(value)
        value = copy.deepcopy(original); value["raw"]["frame_ms"].pop(); variants.append(value)
        value = copy.deepcopy(original); value["integrity"]["user_data_dir"] = str(self.root); variants.append(value)
        value = copy.deepcopy(original); value["integrity"]["initial_profile"]["wins"] = 1; variants.append(value)
        for value in variants:
            with self.assertRaises(ValueError):
                self.validate(request, value, logs)

    def test_supplemental_resource_hashes_remain_checked_when_supplied(self):
        self.contract["runtime_resource_sha256"] = {"res://game.gdc": "b" * 64}
        self.contract["resource_provenance"] = "independent synthetic export entry fixture"
        request = self.prepare(); report, logs = self.evidence(request)
        self.assertEqual(self.validate(request, report, logs)["supplemental_resource_hash_count"], 1)
        report["integrity"]["runtime_resource_sha256"] = {}
        with self.assertRaises(ValueError):
            self.validate(request, report, logs)

    def test_zip_dll_override_and_probe_drift_are_rejected(self):
        request = self.prepare(); report, logs = self.evidence(request)
        paths = [self.archive, Path(request["package"]) / "libEGL.dll",
                 Path(request["override_path"]), Path(request["probe"]) / "release_profile.gd"]
        for path in paths:
            original = path.read_bytes()
            path.write_bytes(original + b"tampered")
            try:
                with self.subTest(path=path), self.assertRaises(ValueError):
                    self.validate(request, report, logs)
            finally:
                path.write_bytes(original)

    def test_override_extra_setting_fails_even_if_manifest_is_recomputed(self):
        request = self.prepare(); report, logs = self.evidence(request)
        path = Path(request["override_path"])
        path.write_bytes(path.read_bytes() + b'config/name="changed"\n')
        request["prepared_manifest"] = probe.manifest(Path(request["package"]))
        with self.assertRaises(ValueError):
            self.validate(request, report, logs)

    def test_loose_production_resource_rejected_even_when_in_delivery_zip(self):
        (self.package / "game.gdc").write_bytes(b"loose production")
        self.make_archive()
        self.contract["zip_sha256"] = probe.sha(self.archive)
        with self.assertRaises(ValueError):
            self.prepare()

    def test_extracted_package_must_match_independent_zip(self):
        (self.package / "libEGL.dll").write_bytes(b"wrong extraction")
        with self.assertRaises(ValueError):
            self.prepare()

    def test_stress_full_pool_sequence_is_checked(self):
        request = self.prepare("stress_180_fixture"); report, logs = self.evidence(request)
        self.assertTrue(self.validate(request, report, logs)["ok"])
        report = copy.deepcopy(report)
        report["population_samples_4hz"][0]["pool"]["active_indices"].reverse()
        with self.assertRaises(ValueError):
            self.validate(request, report, logs)


if __name__ == "__main__":
    unittest.main()
