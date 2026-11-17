"""Export explicitly accepted PixelLab clips as lossless atlases and SpriteFrames.

Uses the project's Godot resource_batch dispatcher, never builds scene trees.
Run with --godot PATH --pillow-path PATH. Review decisions are an explicit allowlist.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "assets/_source/pixellab/2026_11_17_v1"
REVIEW = ROOT / "docs/reviews/2026_11_17_asset_pack"
HEROES = {"ah_ying", "hua_ling", "xing_chuan", "tong_hu"}
PROPS = {"street_lamp", "crystal", "chest"}
PROJECTILES = {"firefly", "dandelion"}


def actor_folder(actor: str) -> Path:
    category = "player" if actor in HEROES else "pickups" if actor in PROPS else (
        "projectiles" if actor in PROJECTILES else "enemies")
    return ROOT / "entities" / category / actor / "animations"


def run(godot: str, *args: str) -> str:
    proc = subprocess.run([godot, "--headless", "--path", str(ROOT), *args],
                          capture_output=True, text=True, encoding="utf-8", timeout=120)
    if proc.returncode or "ERROR:" in proc.stdout + proc.stderr:
        raise RuntimeError(proc.stdout + proc.stderr)
    return proc.stdout + proc.stderr


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--pillow-path", type=Path)
    args = parser.parse_args()
    if args.pillow_path:
        sys.path.insert(0, str(args.pillow_path))
    from PIL import Image

    plan = json.loads((PACK / "plan.json").read_text(encoding="utf-8"))
    decisions = json.loads((PACK / "review_decisions.json").read_text(encoding="utf-8"))
    jobs = plan["jobs"] + [{"name": "ah_ying_idle_reused", "actor": "ah_ying",
                            "kind": "animation", "loop_intended": True,
                            "reuse": "docs/reviews/2026_11_17_pixellab_samples/ah_ying_frames"}]
    libraries: dict[str, list] = {}
    mapping = []
    for job in jobs:
        name, actor = job["name"], job["actor"]
        if job["kind"] != "animation" or decisions.get(name, {}).get("status") != "accepted":
            continue
        folder = ROOT / job["reuse"] if "reuse" in job else PACK / "jobs" / name / "frames"
        files = sorted(folder.glob("frame_*.png"))[1:]  # input frame zero is not an output frame
        if not files:
            raise RuntimeError(f"Missing reviewed frames: {name}")
        dest = actor_folder(actor)
        dest.mkdir(parents=True, exist_ok=True)
        action = name.removeprefix(actor + "_").removesuffix("_fixed").removesuffix("_reused")
        atlas = Image.new("RGBA", (1024, 256 * ((len(files) + 3) // 4)))
        frame_hashes = []
        for index, file in enumerate(files):
            frame = Image.open(file).convert("RGBA")
            assert frame.size == (256, 256), file
            x, y = index % 4 * 256, index // 4 * 256
            atlas.paste(frame, (x, y))  # no mask/compositing: retain every RGBA byte
            assert atlas.crop((x, y, x + 256, y + 256)).tobytes() == frame.tobytes()
            frame_hashes.append(hashlib.sha256(frame.tobytes()).hexdigest())
        target = dest / (action + ".png")
        atlas.save(target)
        resource = "res://" + target.relative_to(ROOT).as_posix()
        libraries.setdefault(actor, []).append((action, resource, len(files), job["loop_intended"]))
        mapping.append({"actor": actor, "content_id": "round" if actor == "shadow" else actor,
                        "animation": action, "source_job": name,
                        "source_frame_indices": [1, len(files)], "atlas": resource,
                        "cell_size": [256, 256], "columns": 4,
                        "frame_rgba_sha256": frame_hashes, "pixel_transform": "none",
                        "fps": 12, "loop": job["loop_intended"], "reverse_facing": "flip_h"})
    # Imported Texture2D resources must exist before resource_batch references them.
    log = run(args.godot, "--import")
    (REVIEW / "resource_import.log").write_text(log, encoding="utf-8")
    dispatcher = ROOT / ".agents/skills/godot/scripts/core/dispatcher.gd"
    for actor, clips in libraries.items():
        reference = Image.open(PACK / "inputs" / (actor + ".png")).convert("RGBA")
        bounds = reference.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox()
        assert bounds is not None, actor
        x0, y0, x1, y1 = bounds
        legacy_height_ratio = 1.0
        if actor not in HEROES | PROPS | PROJECTILES:
            source = plan["sources"]["shield" if actor in {"elite", "scissors"} else actor]
            original = Image.open(ROOT / source["path"]).convert("RGBA")
            cols, rows = source["grid"]
            w, h = original.width // cols, original.height // rows
            ox, oy = source["index"] % cols * w, source["index"] // cols * h
            old_bounds = original.crop((ox, oy, ox + w, oy + h)).getchannel("A").point(
                lambda a: 255 if a > 20 else 0).getbbox()
            legacy_height_ratio = (old_bounds[3] - old_bounds[1]) / (w * 0.60)
        actions = [{"type": "call_method", "method": "clear_all"},
                   {"type": "set_metadata", "metadata": {
                       "visual_bounds": {"__type": "Rect2", "x": x0, "y": y0,
                                         "width": x1 - x0, "height": y1 - y0},
                       "content_id": "round" if actor == "shadow" else actor,
                       "legacy_height_ratio": legacy_height_ratio}}]
        for action, texture, count, loop in clips:
            for method, values in [("add_animation", [action]), ("set_animation_speed", [action, 12]),
                                   ("set_animation_loop", [action, loop])]:
                actions.append({"type": "call_method", "method": method, "args": values})
            for i in range(count):
                frame = {"__resource_type": "AtlasTexture", "properties": {
                    "atlas": {"__resource": texture}, "region": {"__type": "Rect2",
                    "x": i % 4 * 256, "y": i // 4 * 256, "width": 256, "height": 256}}}
                actions.append({"type": "call_method", "method": "add_frame", "args": [action, frame]})
        resource_path = "res://" + (actor_folder(actor) / "frames.tres").relative_to(ROOT).as_posix()
        params = {"resource_path": resource_path, "resource_type": "SpriteFrames",
                  "create_if_missing": True, "actions": actions}
        result = run(args.godot, "--script", str(dispatcher), "resource_batch",
                     json.dumps(params, separators=(",", ":")))
        if '"ok":true' not in result.replace(" ", ""):
            raise RuntimeError(result)
        print(actor, len(clips), "clips", flush=True)
        # A separate first-pose texture lets the production scene show real art in the editor.
        first_clip = next((c for c in clips if c[0] == "idle"), clips[0])
        pose_path = "res://" + (actor_folder(actor) / "rest_pose.tres").relative_to(ROOT).as_posix()
        pose_params = {"resource_path": pose_path, "resource_type": "AtlasTexture",
                       "create_if_missing": True, "actions": [{"type": "set_properties",
                       "properties": {"atlas": {"__resource": first_clip[1]},
                       "region": {"__type": "Rect2", "x": 0, "y": 0,
                                  "width": 256, "height": 256}}}]}
        run(args.godot, "--script", str(dispatcher), "resource_batch",
            json.dumps(pose_params, separators=(",", ":")))
    (PACK / "runtime_mapping.json").write_text(json.dumps(mapping, indent=2), encoding="utf-8")
    print("Exported", len(mapping), "clips into", len(libraries), "libraries")


if __name__ == "__main__":
    main()
