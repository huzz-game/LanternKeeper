"""Meaningful acceptance regressions: layout, hue, small details and mask abuse."""
from contextlib import redirect_stdout, redirect_stderr
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import visual_compare as vc


class VisualCompareTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="lantern_visual_tests_")
        self.root = Path(self.temp.name)
        self.reference = self.root / "reference.png"
        self.actual = self.root / "actual.png"
        self.image = np.zeros((128, 192, 4), dtype=np.uint8)
        self.image[:] = [25, 30, 58, 255]
        self.image[24:104, 32:160, :3] = [215, 185, 90]
        self.image[26:102, 34:158, :3] = [45, 60, 85]
        self.image[45:55, 60:130, :3] = [240, 230, 200]
        Image.fromarray(self.image).save(self.reference)
        Image.fromarray(self.image).save(self.actual)

    def tearDown(self):
        self.temp.cleanup()

    def save_actual(self, pixels):
        Image.fromarray(pixels).save(self.actual)

    def test_identical_image_passes_and_infinite_psnr_is_json_safe(self):
        report, *_ = vc.compare(self.reference, self.actual)
        self.assertTrue(report["passed"])
        self.assertEqual(report["classification"], "pixel_identical")
        self.assertEqual(report["global"]["mae"], 0)
        self.assertEqual(report["global"]["ssim"]["mean"], 1)
        self.assertTrue(report["global"]["psnr_infinite"])
        json.dumps(report, allow_nan=False)

    def test_one_pixel_layout_shift_fails(self):
        self.save_actual(np.roll(self.image, 1, axis=1))
        report, *_ = vc.compare(self.reference, self.actual)
        self.assertFalse(report["passed"])
        self.assertLess(report["global"]["ssim"]["mean"], 0.999)

    def test_hue_change_fails_even_for_similar_luminance(self):
        changed = self.image.copy()
        changed[26:102, 34:158, :3] = [80, 49, 90]
        self.save_actual(changed)
        report, *_ = vc.compare(self.reference, self.actual)
        self.assertFalse(report["passed"])
        self.assertGreater(report["global"]["mae"], 0.25)

    def test_missing_border_fails(self):
        changed = self.image.copy()
        changed[24:26, 32:160, :3] = [25, 30, 58]
        self.save_actual(changed)
        report, *_ = vc.compare(self.reference, self.actual)
        self.assertFalse(report["passed"])
        self.assertGreater(report["global"]["max_tile_changed_fraction"], 0.01)

    def test_small_missing_detail_cannot_hide_in_global_average(self):
        big = np.full((720, 1280, 4), 255, dtype=np.uint8)
        Image.fromarray(big).save(self.reference)
        big[20:24, 20:24, :3] = 0
        self.save_actual(big)
        report, *_ = vc.compare(self.reference, self.actual, {"thresholds": {"max_rmse": 2}})
        self.assertLess(report["global"]["mae"], 0.25)
        self.assertFalse(report["passed"])
        self.assertGreater(report["global"]["max_tile_mae"], 1)

    def test_dimensions_require_explicit_equal_aspect_scaling(self):
        scaled = np.asarray(Image.fromarray(self.image).resize((384, 256), Image.Resampling.LANCZOS))
        self.save_actual(scaled)
        with self.assertRaisesRegex(ValueError, "dimensions differ"):
            vc.compare(self.reference, self.actual)
        report, *_ = vc.compare(self.reference, self.actual, scale_reference=True)
        self.assertTrue(report["passed"])
        self.assertEqual(report["transform"]["scale"], 2)
        self.assertNotEqual(report["classification"], "pixel_identical")

    def test_aspect_ratio_change_is_rejected_even_when_resize_requested(self):
        self.save_actual(self.image[:, :128])
        with self.assertRaisesRegex(ValueError, "Aspect ratios differ"):
            vc.compare(self.reference, self.actual, scale_reference=True)

    def test_explicit_letterbox_preserves_all_content_and_reports_padding(self):
        self.save_actual(np.zeros((160, 192, 4), dtype=np.uint8))
        report, reference, *_ = vc.compare(self.reference, self.actual, letterbox_reference=True)
        self.assertEqual(report["transform"]["padding_ltrb"], [0, 16, 0, 16])
        self.assertTrue(np.array_equal(reference[16:144], self.image))
        self.assertFalse(report["transform"]["padding_excluded_from_metrics"])
        self.assertEqual(report["unmasked_coverage"], 1)
        self.assertFalse(report["passed"])

    def test_explicit_mask_is_visible_and_never_pixel_identical(self):
        changed = self.image.copy()
        changed[2:10, 2:10, :3] = 255
        self.save_actual(changed)
        config = {"exclude": [{"name": "timer", "rect": [2, 2, 8, 8], "reason": "unfixed clock"}]}
        report, *_ = vc.compare(self.reference, self.actual, config)
        self.assertTrue(report["passed"])
        self.assertGreater(report["excluded_fraction"], 0)
        self.assertEqual(report["classification"], "within_explicit_tolerance")

    def test_full_or_excessive_masks_are_rejected(self):
        for rect in ([0, 0, 192, 128], [0, 0, 192, 40]):
            with self.subTest(rect=rect), self.assertRaisesRegex(ValueError, "hard limit"):
                vc.compare(self.reference, self.actual, {"exclude": [
                    {"name": "everything", "rect": rect, "reason": "not allowed"}]})

    def test_region_cannot_be_hidden_by_a_small_global_mask(self):
        config = {"regions": [{"name": "button", "rect": [10, 10, 20, 20]}],
                  "exclude": [{"name": "hide_button", "rect": [10, 10, 20, 20], "reason": "bad mask"}]}
        with self.assertRaisesRegex(ValueError, "coverage below"):
            vc.compare(self.reference, self.actual, config)

    def test_named_regions_record_independent_failure(self):
        changed = self.image.copy()
        changed[24:26, 32:160, :3] = 0
        self.save_actual(changed)
        report, *_ = vc.compare(self.reference, self.actual, {"regions": [
            {"name": "panel_border", "rect": [32, 24, 128, 16]},
            {"name": "quiet_corner", "rect": [0, 0, 20, 20]}]})
        self.assertFalse(report["regions"][0]["passed"])
        self.assertTrue(report["regions"][1]["passed"])

    def test_alpha_change_is_detected(self):
        changed = self.image.copy()
        changed[24:104, 32:160, 3] = 0
        self.save_actual(changed)
        report, *_ = vc.compare(self.reference, self.actual)
        self.assertFalse(report["passed"])
        self.assertGreater(report["global"]["alpha_mae"], 0)

    def test_invalid_threshold_and_rectangle_are_rejected(self):
        for config in ({"thresholds": {"min_ssim": float("nan")}},
                       {"thresholds": {"typo": 10}},
                       {"regions": [{"name": "bad", "rect": [190, 0, 10, 10]}]},
                       {"exclude": [{"name": "bad", "rect": [0, 0, 2, 2]}]}):
            with self.subTest(config=config), self.assertRaises(ValueError):
                vc.compare(self.reference, self.actual, config)

    def test_cli_evidence_hashes_and_exit_status(self):
        out = self.root / "evidence"
        before = vc.digest(self.reference), vc.digest(self.actual)
        with redirect_stdout(io.StringIO()):
            code = vc.main([str(self.reference), str(self.actual), "--out", str(out)])
        self.assertEqual(code, 0)
        report = json.loads((out / "report.json").read_text())
        self.assertTrue(report["command"])
        for artifact in report["artifacts"].values():
            self.assertEqual(vc.digest(Path(artifact["path"])), artifact["sha256"])
        self.assertEqual(before, (vc.digest(self.reference), vc.digest(self.actual)))
        self.save_actual(np.roll(self.image, 2, axis=1))
        with redirect_stdout(io.StringIO()):
            self.assertEqual(vc.main([str(self.reference), str(self.actual), "--out", str(out)]), 1)

    def test_cli_will_not_overwrite_an_input(self):
        protected = self.root / "overlay.png"
        Image.fromarray(self.image).save(protected)
        before = vc.digest(protected)
        with redirect_stderr(io.StringIO()):
            code = vc.main([str(protected), str(self.actual), "--out", str(self.root)])
        self.assertEqual(code, 2)
        self.assertEqual(before, vc.digest(protected))


if __name__ == "__main__":
    unittest.main()
