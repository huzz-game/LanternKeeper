"""Read-only image acceptance with explicit transforms and inspectable evidence.

Example: python tools/visual_compare.py reference.png actual.png --out build/visual/menu
Exit 0: every gate passed; 1: measured mismatch; 2: invalid comparison or input.
Only evidence PNGs and JSON are written; input images are never modified.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys
from typing import Any

import numpy as np
from PIL import Image, __version__ as pillow_version


DEFAULT_THRESHOLDS = {
    "max_mae": 0.25,
    "max_rmse": 1.0,
    "min_ssim": 0.999,
    "pixel_tolerance": 2,
    "max_changed_fraction": 0.001,
    "max_tile_mae": 1.0,
    "max_tile_changed_fraction": 0.01,
}
TILE_SIZE = 32
MAX_MASK_FRACTION = 0.20


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_image(path: Path) -> tuple[np.ndarray, dict[str, Any]]:
    with Image.open(path) as source:
        # EXIF orientation is not silently applied: screenshots / references must
        # already have their intended orientation.
        orientation = source.getexif().get(274, 1)
        if orientation not in (1, None):
            raise ValueError(f"{path}: EXIF orientation must be normalized explicitly")
        rgba = np.asarray(source.convert("RGBA"), dtype=np.uint8).copy()
        metadata = {"path": str(path.resolve()), "sha256": digest(path),
                    "size": list(source.size), "mode": source.mode,
                    "has_icc_profile": bool(source.info.get("icc_profile")),
                    "icc_sha256": hashlib.sha256(source.info.get("icc_profile", b"")).hexdigest()}
    return rgba, metadata


def validate_rect(entry: dict[str, Any], width: int, height: int) -> tuple[int, int, int, int]:
    if not isinstance(entry, dict) or not isinstance(entry.get("name"), str) or not entry["name"].strip():
        raise ValueError("Every region / exclusion needs a nonempty name")
    rect = entry.get("rect")
    if not isinstance(rect, list) or len(rect) != 4 or any(type(v) is not int for v in rect):
        raise ValueError(f"{entry['name']}: rect must be integer [x, y, width, height]")
    x, y, w, h = rect
    if x < 0 or y < 0 or w < 1 or h < 1 or x + w > width or y + h > height:
        raise ValueError(f"{entry['name']}: rect outside image or empty")
    return x, y, w, h


def valid_mask(config: dict[str, Any], width: int, height: int) -> tuple[np.ndarray, list[dict[str, Any]]]:
    valid = np.ones((height, width), dtype=bool)
    exclusions = config.get("exclude", [])
    if not isinstance(exclusions, list):
        raise ValueError("exclude must be a list")
    names: set[str] = set()
    for entry in exclusions:
        x, y, w, h = validate_rect(entry, width, height)
        if not isinstance(entry.get("reason"), str) or not entry["reason"].strip():
            raise ValueError(f"{entry['name']}: exclusion requires a reason")
        if entry["name"] in names:
            raise ValueError("Exclusion names must be unique")
        names.add(entry["name"])
        valid[y:y + h, x:x + w] = False
    fraction = 1.0 - float(valid.mean())
    if fraction > MAX_MASK_FRACTION + 1e-12:
        raise ValueError(f"Excluded {fraction:.2%}; hard limit is {MAX_MASK_FRACTION:.0%}")
    return valid, exclusions


def box_mean(values: np.ndarray, size: int) -> np.ndarray:
    """Uniform valid-window mean, with no padding or image alignment."""
    integral = np.pad(values, ((1, 0), (1, 0)), mode="constant").cumsum(0).cumsum(1)
    return (integral[size:, size:] - integral[:-size, size:]
            - integral[size:, :-size] + integral[:-size, :-size]) / (size * size)


def local_ssim(reference: np.ndarray, actual: np.ndarray, valid: np.ndarray) -> dict[str, Any]:
    # RGB luminance SSIM; RGB + alpha pixel gates separately catch equal-luma hues.
    size = min(7, reference.shape[0], reference.shape[1])
    a = reference[..., :3].astype(np.float64) @ np.array([0.2126, 0.7152, 0.0722])
    b = actual[..., :3].astype(np.float64) @ np.array([0.2126, 0.7152, 0.0722])
    ma, mb = box_mean(a, size), box_mean(b, size)
    va = np.maximum(0.0, box_mean(a * a, size) - ma * ma)
    vb = np.maximum(0.0, box_mean(b * b, size) - mb * mb)
    cov = box_mean(a * b, size) - ma * mb
    # Integral sums can leave tiny negative roundoff on constant patches.
    bound = np.sqrt(va * vb)
    cov = np.clip(cov, -bound, bound)
    c1, c2 = (0.01 * 255) ** 2, (0.03 * 255) ** 2
    scores = ((2 * ma * mb + c1) * (2 * cov + c2)) / ((ma * ma + mb * mb + c1) * (va + vb + c2))
    # Windows touching even one excluded pixel cannot hide it in their average.
    windows = box_mean(valid.astype(np.float64), size) >= 1.0 - 1e-12
    if not np.any(windows):
        raise ValueError("No fully visible SSIM window remains in a compared region")
    samples = scores[windows]
    return {"mean": float(samples.mean()), "minimum": float(samples.min()),
            "p05": float(np.quantile(samples, 0.05)), "window_size": size,
            "valid_windows": int(samples.size), "total_windows": int(scores.size),
            "method": "uniform local luminance SSIM, population moments, valid windows only"}


def metrics(reference: np.ndarray, actual: np.ndarray, valid: np.ndarray, tolerance: int) -> dict[str, Any]:
    if not np.any(valid):
        raise ValueError("A compared region may not be entirely masked")
    delta = np.abs(reference.astype(np.float64) - actual.astype(np.float64))
    compared = delta[valid]
    # RGB means are not diluted by a usually identical opaque alpha channel.
    rgb = compared[:, :3]
    mse = float(np.mean(rgb * rgb))
    channel_max = delta.max(axis=2)
    changed = (channel_max > tolerance) & valid
    tiles: list[dict[str, Any]] = []
    height, width = valid.shape
    for y in range(0, height, TILE_SIZE):
        for x in range(0, width, TILE_SIZE):
            v = valid[y:y + TILE_SIZE, x:x + TILE_SIZE]
            if not np.any(v):
                continue
            d = delta[y:y + TILE_SIZE, x:x + TILE_SIZE][v]
            tiles.append({"rect": [x, y, min(TILE_SIZE, width - x), min(TILE_SIZE, height - y)],
                          "compared_pixels": int(v.sum()), "mae": float(d[:, :3].mean()),
                          "changed_fraction": float(np.mean(d.max(axis=1) > tolerance))})
    ranked = sorted(tiles, key=lambda item: (item["changed_fraction"], item["mae"]), reverse=True)
    return {"mae": float(rgb.mean()), "rmse": math.sqrt(mse),
            "psnr_db": None if mse == 0.0 else 10.0 * math.log10(255.0 ** 2 / mse),
            "psnr_infinite": mse == 0.0, "alpha_mae": float(compared[:, 3].mean()),
            "max_channel_error": float(compared.max()),
            "exact_equal": bool(np.all(compared == 0)),
            "changed_pixels": int(changed.sum()), "changed_fraction": float(changed.sum() / valid.sum()),
            "compared_pixels": int(valid.sum()), "coverage": float(valid.mean()),
            "ssim": local_ssim(reference, actual, valid),
            "max_tile_mae": max(item["mae"] for item in tiles),
            "max_tile_changed_fraction": max(item["changed_fraction"] for item in tiles),
            "tile_size": TILE_SIZE, "worst_tiles": ranked[:12]}


def threshold_failures(data: dict[str, Any], thresholds: dict[str, Any]) -> list[str]:
    failures = []
    for metric, threshold in [("mae", "max_mae"), ("rmse", "max_rmse"),
                              ("changed_fraction", "max_changed_fraction"),
                              ("max_tile_mae", "max_tile_mae"),
                              ("max_tile_changed_fraction", "max_tile_changed_fraction")]:
        if data[metric] > thresholds[threshold]:
            failures.append(f"{metric}={data[metric]:.8g} > {threshold}={thresholds[threshold]}")
    if data["ssim"]["mean"] < thresholds["min_ssim"]:
        failures.append(f"ssim={data['ssim']['mean']:.8g} < min_ssim={thresholds['min_ssim']}")
    return failures


def read_thresholds(config: dict[str, Any]) -> dict[str, Any]:
    thresholds = dict(DEFAULT_THRESHOLDS)
    given = config.get("thresholds", {})
    if not isinstance(given, dict) or set(given) - set(thresholds):
        raise ValueError("Unknown threshold name or invalid thresholds object")
    thresholds.update(given)
    for key, value in thresholds.items():
        if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or value < 0:
            raise ValueError(f"Invalid threshold {key}")
        if ("fraction" in key or key == "min_ssim") and value > 1:
            raise ValueError(f"{key} must be between 0 and 1")
    if type(thresholds["pixel_tolerance"]) is not int or thresholds["pixel_tolerance"] > 255:
        raise ValueError("pixel_tolerance must be an integer from 0 to 255")
    return thresholds


def compare(reference_path: Path, actual_path: Path, config: dict[str, Any] | None = None,
            scale_reference: bool = False,
            letterbox_reference: bool = False) -> tuple[dict[str, Any], np.ndarray, np.ndarray, np.ndarray]:
    config = config or {}
    if set(config) - {"regions", "exclude", "thresholds"}:
        raise ValueError("Unknown config keys")
    thresholds = read_thresholds(config)
    reference, ref_meta = read_image(reference_path)
    actual, actual_meta = read_image(actual_path)
    if ref_meta["icc_sha256"] != actual_meta["icc_sha256"]:
        raise ValueError("ICC profiles differ; normalize color space explicitly before comparison")
    transform: dict[str, Any] = {"kind": "none"}
    if reference.shape != actual.shape:
        if not scale_reference and not letterbox_reference:
            raise ValueError("Image dimensions differ; explicit --scale-reference or --letterbox-reference is required")
        rh, rw = reference.shape[:2]
        ah, aw = actual.shape[:2]
        if rw * ah != aw * rh and not letterbox_reference:
            raise ValueError("Aspect ratios differ; cropping, stretching and alignment are forbidden")
        scale = min(aw / rw, ah / rh)
        target = (max(1, round(rw * scale)), max(1, round(rh * scale)))
        resized = Image.fromarray(reference).resize(target, Image.Resampling.LANCZOS)
        left, top = (aw - target[0]) // 2, (ah - target[1]) // 2
        if letterbox_reference:
            canvas = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
            canvas.paste(resized, (left, top))
            reference = np.asarray(canvas).copy()
        else:
            reference = np.asarray(resized).copy()
        transform = {"kind": "explicit_reference_letterbox" if letterbox_reference else "uniform_reference_resize",
                     "filter": "LANCZOS", "scale": scale, "from": [rw, rh], "to": [aw, ah],
                     "resized_content": list(target), "rounding": "nearest raster pixel",
                     "padding_ltrb": [left, top, aw - target[0] - left, ah - target[1] - top],
                     "padding_rgba": [0, 0, 0, 0], "padding_excluded_from_metrics": False}
    height, width = actual.shape[:2]
    valid, exclusions = valid_mask(config, width, height)
    global_data = metrics(reference, actual, valid, thresholds["pixel_tolerance"])
    global_data["failures"] = threshold_failures(global_data, thresholds)
    global_data["passed"] = not global_data["failures"]
    regions = []
    entries = config.get("regions", [])
    if not isinstance(entries, list):
        raise ValueError("regions must be a list")
    names: set[str] = set()
    for entry in entries:
        x, y, w, h = validate_rect(entry, width, height)
        if entry["name"] in names:
            raise ValueError("Region names must be unique")
        names.add(entry["name"])
        region_valid = valid[y:y + h, x:x + w]
        if float(region_valid.mean()) < 1.0 - MAX_MASK_FRACTION - 1e-12:
            raise ValueError(f"{entry['name']}: region coverage below 80%")
        data = metrics(reference[y:y + h, x:x + w], actual[y:y + h, x:x + w],
                       region_valid, thresholds["pixel_tolerance"])
        data.update(name=entry["name"], rect=[x, y, w, h])
        data["failures"] = threshold_failures(data, thresholds)
        data["passed"] = not data["failures"]
        regions.append(data)
    passed = global_data["passed"] and all(item["passed"] for item in regions)
    exact_full = (global_data["exact_equal"] and bool(valid.all()) and transform["kind"] == "none")
    report = {"schema_version": 1, "passed": passed,
              "classification": "pixel_identical" if exact_full else ("within_explicit_tolerance" if passed else "mismatch"),
              "reference": ref_meta, "actual": actual_meta, "transform": transform,
              "thresholds": thresholds, "thresholds_changed_from_default": thresholds != DEFAULT_THRESHOLDS,
              "excluded_fraction": 1.0 - float(valid.mean()), "unmasked_coverage": float(valid.mean()),
              "exclusions": exclusions, "global": global_data, "regions": regions,
              "runtime": {"python": sys.version.split()[0], "pillow": pillow_version,
                          "numpy": np.__version__},
              "policy": {"max_excluded_fraction": MAX_MASK_FRACTION, "automatic_alignment": False,
                         "automatic_cropping": False, "pixel_units": "unmanaged sRGB-like 0..255 encoded RGB; alpha checked separately",
                         "semantic_equivalence_proven": False,
                         "same_game_state_verified_by_tool": False}}
    return report, reference, actual, valid


def write_evidence(out: Path, report: dict[str, Any], reference: np.ndarray,
                   actual: np.ndarray, valid: np.ndarray) -> None:
    out.mkdir(parents=True, exist_ok=True)
    delta = np.abs(reference.astype(np.int16) - actual.astype(np.int16)).max(axis=2).astype(np.uint8)
    # Fixed (not per-image normalized) gain keeps heatmaps comparable across runs.
    strength = np.minimum(delta.astype(np.uint16) * 8, 255).astype(np.uint8)
    heat = np.zeros_like(reference[..., :3])
    heat[..., 0] = strength
    heat[..., 1] = strength // 4
    heat[~valid] = [48, 96, 192]
    overlay = ((reference.astype(np.uint16) + actual.astype(np.uint16)) // 2).astype(np.uint8)
    mask = np.where(valid, 255, 0).astype(np.uint8)
    paths = {"overlay": out / "overlay.png", "difference": out / "difference.png",
             "heatmap": out / "heatmap.png", "coverage_mask": out / "coverage_mask.png"}
    Image.fromarray(overlay).save(paths["overlay"])
    Image.fromarray(delta).save(paths["difference"])
    Image.fromarray(heat).save(paths["heatmap"])
    Image.fromarray(mask).save(paths["coverage_mask"])
    report["artifacts"] = {name: {"path": str(path.resolve()), "sha256": digest(path)}
                           for name, path in paths.items()}
    report["heatmap_legend"] = {"red": "max RGBA channel difference multiplied by 8, capped at 255",
                                "blue": "explicitly excluded; raw difference.png still includes these pixels"}
    (out / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2, allow_nan=False), encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("actual", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--config", type=Path)
    sizing = parser.add_mutually_exclusive_group()
    sizing.add_argument("--scale-reference", action="store_true", help="Explicit equal-aspect reference resize; never crop or register")
    sizing.add_argument("--letterbox-reference", action="store_true", help="Explicit uniform reference fit plus transparent padding; padding remains checked")
    args = parser.parse_args(argv)
    command = [sys.executable, str(Path(__file__).resolve()), *(argv if argv is not None else sys.argv[1:])]
    try:
        # Prevent overwriting an input that happened to be called overlay.png etc.
        protected = {args.reference.resolve(), args.actual.resolve()}
        if args.config:
            protected.add(args.config.resolve())
        if any((args.out / name).resolve() in protected for name in
               ["overlay.png", "difference.png", "heatmap.png", "coverage_mask.png", "report.json"]):
            raise ValueError("Evidence output would overwrite an input")
        config = json.loads(args.config.read_text(encoding="utf-8-sig")) if args.config else {}
        if not isinstance(config, dict):
            raise ValueError("Config must be a JSON object")
        report, reference, actual, valid = compare(args.reference, args.actual, config,
                                                   args.scale_reference, args.letterbox_reference)
        report["command"] = command
        if args.config:
            report["config"] = {"path": str(args.config.resolve()), "sha256": digest(args.config)}
        write_evidence(args.out, report, reference, actual, valid)
        print(json.dumps({"passed": report["passed"], "classification": report["classification"],
                          "mae": report["global"]["mae"], "ssim": report["global"]["ssim"]["mean"],
                          "coverage": report["unmasked_coverage"],
                          "report": str((args.out / "report.json").resolve())}, ensure_ascii=False))
        return 0 if report["passed"] else 1
    except (OSError, ValueError, TypeError, KeyError) as error:
        print(json.dumps({"passed": False, "invalid_comparison": True, "error": str(error),
                          "command": command}, ensure_ascii=False), file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
