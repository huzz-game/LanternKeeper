"""Prepare, submit, retrieve and preview a bounded PixelLab asset pack.

Requires Pillow (optionally --pillow-path). Credentials use pixellab_mcp.load_token;
request records contain local image paths, never the token or inline image bytes.
Submission receipts prevent accidental duplicate paid calls on rerun.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import re
import shutil
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from pixellab_mcp import PixelLabMCPClient, extract_texts_and_images, load_token

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "assets/_source/pixellab/2026_11_17_v1"
REVIEW = ROOT / "docs/reviews/2026_11_17_asset_pack"


def save(path: Path, data: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


def read(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def prepare() -> None:
    from PIL import Image, ImageDraw

    PACK.mkdir(parents=True, exist_ok=True)
    REVIEW.mkdir(parents=True, exist_ok=True)
    if (PACK / "plan.json").exists():
        print("Prepared plan already exists; keeping it.")
        return
    sources = {}

    def source(name: str, path: str, grid=(1, 1), index=0, flip=False,
               direction="south-east", subject="", pose="standing in place") -> None:
        original = Image.open(ROOT / path).convert("RGBA")
        w, h = original.width // grid[0], original.height // grid[1]
        x, y = index % grid[0] * w, index // grid[0] * h
        im = original.crop((x, y, x + w, y + h))
        bbox = im.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox()
        if bbox:
            im = im.crop(bbox)
        if flip:
            im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        im.thumbnail((216, 216), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (256, 256))
        canvas.alpha_composite(im, ((256 - im.width) // 2, 240 - im.height))
        p = PACK / "inputs" / (name + ".png")
        p.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(p)
        sources[name] = {"path": path, "grid": grid, "index": index,
                         "flipped_to_face_right": flip, "direction": direction,
                         "subject": subject, "pose": pose,
                         "source_sha256": hashlib.sha256((ROOT / path).read_bytes()).hexdigest()}

    source("ah_ying", "entities/player/ah_ying/ah_ying.png",
           subject="a chibi girl in an indigo hooded cloak with glowing antennae holding a golden flame lantern")
    shutil.copyfile(ROOT / "docs/reviews/2026_11_17_pixellab_samples/input_256.png",
                    PACK / "inputs/ah_ying.png")
    sources["ah_ying"]["preparation"] = "Exact prior approved sample input; reused for pose consistency"
    for i, (name, subject) in enumerate([
        ("hua_ling", "a chibi girl gardener in a green flower hood holding a pink flower-bud lantern"),
        ("xing_chuan", "a chibi silver-haired boy in a blue star-patterned pointed hat holding an armillary lantern"),
        ("tong_hu", "a small friendly brass robot with a glowing lantern head, red scarf and apron"),
    ]):
        source(name, "entities/player/ah_ying/lantern_friends.png", (3, 1), i,
               subject=subject)
    enemy_specs = [
        ("shadow", "a round purple shadow blob with two cream glowing eyes", "south-east", False),
        ("bat", "a round purple bat shadow with two spread wings and cream eyes", "south", False),
        ("moth", "a fluffy cream and lavender moth shadow with four wings and two glowing eyes", "south", False),
        ("worm", "a purple segmented caterpillar with mint leaf antennae and glowing eyes", "south-east", True),
        ("mist", "a swirling purple mist creature with two cream glowing eyes", "south", False),
        ("shield", "a small purple armored shadow knight carrying a bronze shield and short sword", "south-east", False),
        ("eye", "one large amber slit-pupil eye surrounded by a round purple cloud body", "south", False),
        ("witch", "a small faceless purple mist witch in a star-decorated hat with glowing eyes", "south-east", False),
    ]
    for i, (name, subject, direction, flip) in enumerate(enemy_specs):
        source(name, "entities/enemies/shadows/shadows_clean.png", (4, 2), i,
               flip, direction, subject, "resting in the pose shown in the input")
    for name, i, subject in [
        ("street_lamp", 4, "a standing brass street lantern on a small stone base"),
        ("crystal", 5, "a stationary cluster of cyan crystals on dark stones"),
        ("chest", 7, "a closed rounded wooden treasure chest with brass bands"),
    ]:
        source(name, "stages/meadow/world_props.png", (4, 2), i,
               subject=subject, pose="stationary on the ground")
    for name, i, subject in [
        ("firefly", 0, "a honey-gold flame sprite with two small translucent wings and a friendly face"),
        ("dandelion", 7, "a pale dandelion seed tuft with a curving mint stem"),
    ]:
        source(name, "assets/vfx/ability_icons.png", (4, 2), i,
               subject=subject, pose="floating in place")
    jobs = []

    def animation(actor: str, action: str, motion: str, frames=16, loop=True) -> None:
        s = sources.get(actor, {"direction": "south-east", "subject": actor,
                                "pose": "hovering in place facing slightly toward viewer right"})
        constraints = (" Fixed camera and fixed facing exactly as the input, no turns or back view. "
                       "Keep the character centered, original proportions and equipment. "
                       "No camera zoom, no new scenery, no text.")
        if loop:
            constraints += " Complete one small repeatable cycle returning to the starting pose."
        jobs.append({"name": actor + "_" + action, "actor": actor,
                     "kind": "animation", "loop_intended": loop,
                     "tool": "animate_image_pixminimax",
                     "arguments": {"description": motion + constraints,
                                   "frame_count": frames, "no_background": True,
                                   "enhance_prompt": False, "view": "low top-down",
                                   "direction": s["direction"], "subject_description": s["subject"],
                                   "initial_pose": s["pose"], "seed": 171100 + len(jobs)}})

    for hero in ["ah_ying", "hua_ling", "xing_chuan", "tong_hu"]:
        if hero != "ah_ying":
            animation(hero, "idle", "Very gentle idle breathing. Feet planted, accessories sway slightly.", 8)
        animation(hero, "walk", "Walk briskly IN PLACE facing toward viewer right at the original three-quarter angle. "
                  "Alternate the feet with small steps, body bob gentle, held lantern and clothing sway with delayed motion.")
        animation(hero, "cast", "One brief casting gesture: lean forward slightly, lift the leading hand or lantern, "
                  "make a small outward thrust, then return to rest. Feet stay planted. No large magic effect obscures the body.", 8, False)
    for actor, motion in [
        ("shadow", "Small soft squash-and-stretch hopping cycle in place, preserve round body and two eyes."),
        ("bat", "Flap both wings in a small rhythmic cycle while hovering in place, body steady."),
        ("moth", "Gently flutter all wings while hovering in place, antennae lag slightly."),
        ("worm", "Crawl IN PLACE toward viewer right, a gentle wave passes through body segments and little feet alternate."),
        ("mist", "Swirl the outer wisps slowly around the steady face, subtle hover with no net drift."),
        ("shield", "March IN PLACE toward viewer right, keep the shield and sword on their original sides."),
        ("eye", "Slow hovering breath, outer purple cloud wisps curl gently, keep the large eye open and centered."),
        ("witch", "Hover gently in place, hat tip and cape sway with delayed motion, face orientation remains fixed."),
    ]:
        animation(actor, "move", motion)
    animation("eye", "blink", "The large eye slowly closes completely, holds briefly, then opens again. Purple body stays centered.", 16, False)
    animation("witch", "cast", "One short spell gesture: cape lifts slightly, body leans forward, a few purple wisps curl outward then settle.", 16, False)
    animation("street_lamp", "flicker", "The flame inside the glass flickers gently. Keep the metal pole, glass and stone base completely still.", 8)
    animation("crystal", "shimmer", "A small light shimmer travels over the crystal facets. Crystal geometry and base remain completely stationary.", 8)
    animation("chest", "open", "The closed chest lid hinges backward and opens, revealing a soft warm glow. Base stays still. End with the lid open.", 16, False)
    animation("firefly", "flutter", "Tiny wings flutter while the flame tip gently flickers. Stay centered with no translation.", 8)
    animation("dandelion", "float", "Seed filaments and the curving stem gently sway in place as if in a light breeze. Keep the original orientation.", 8)
    for name, subject in [
        ("elite", "a small floating purple shadow lantern-snuffer, oversized bell-shaped hood, two worried cream glowing eyes, carrying a short unlit candle extinguisher, no armor or shield"),
        ("scissors", "a small purple shadow tailor, two glowing cream eyes, hood shaped like folded fabric, holding one oversized blunt brass pair of scissors, no armor or sword"),
    ]:
        sources[name] = {"direction": "south-east", "subject": subject,
                         "pose": "hovering in place facing slightly toward viewer right",
                         "generated_base": True}
        jobs.append({"name": name + "_base", "actor": name, "kind": "image",
                     "tool": "create_image_pro", "style_actor": "shield",
                     "arguments": {"description": subject + ". Full body isolated game sprite, friendly cozy nocturnal fantasy. "
                                    "Low top-down three-quarter front view facing viewer RIGHT, same camera angle and outline style as reference. "
                                    "Indigo violet body, warm cream eyes, restrained bronze details. Large clear silhouette, generous transparent margin. "
                                    "One character, no letters, no ground or scene.",
                                    "width": 256, "height": 256, "no_background": True,
                                    "seed": 171200 + len(jobs)}})
        animation(name, "move", "Hover slowly in place, cloak hem and held tool sway subtly. Keep both eyes visible and the tool shape stable.")
    plan = {"date": "2026-11-17", "scope": "current runtime roster and existing prop/skill sprites",
            "approval": "User accepted PixelLab sample style and requested required assets with correct view",
            "facing_policy": "One original facing plus horizontal mirror. No up/down/back views. Front-facing symmetric enemies remain front-facing.",
            "movement_policy": "World movement remains omnidirectional; visual facing only follows horizontal movement",
            "terrain_policy": "Orthographic square top-down ground; no isometric diamond or extruded blocks",
            "reused_animation": "docs/reviews/2026_11_17_pixellab_samples/ah_ying_frames",
            "existing_assets_reused": ["stages/meadow/ground_atlas.png", "stages/meadow/flower_clumps.png",
                                       "stages/meadow/world_props.png", "assets/vfx/ability_icons.png",
                                       "docs/reviews/2026_11_17_pixellab_samples"],
            "sources": sources, "jobs": jobs}
    save(PACK / "plan.json", plan)
    canvas = Image.new("RGB", (5 * 256, 4 * 280), "#1e1b4b")
    draw = ImageDraw.Draw(canvas)
    for i, path in enumerate(sorted((PACK / "inputs").glob("*.png"))):
        im = Image.open(path).convert("RGBA")
        x, y = i % 5 * 256, i // 5 * 280
        canvas.paste(im, (x, y + 20), im)
        draw.text((x + 8, y + 4), path.stem, fill="#fff4dc")
    canvas.save(REVIEW / "prepared_inputs.jpg")
    print(f"Prepared {len(jobs)} jobs and {len(sources)} subjects.")


def submit(limit: int) -> None:
    plan = read(PACK / "plan.json")
    c = PixelLabMCPClient(load_token())
    count = 0
    for job in sorted(plan["jobs"], key=lambda item: item["kind"] != "image"):
        folder = PACK / "jobs" / job["name"]
        receipt = folder / "submission.json"
        if receipt.exists():
            previous = "\n".join(extract_texts_and_images(read(receipt))[0])
            if "rate limit exceeded" not in previous or re.search(r"job_id: [0-9a-f-]{36}", previous):
                continue
            save(folder / "rate_limit_rejection.json", read(receipt))
        elif (folder / "submission_started.json").exists():
            continue
        image_path = PACK / "inputs" / (job["actor"] + ".png")
        if job["kind"] == "animation" and not image_path.exists():
            continue
        args = dict(job["arguments"])
        save(folder / "request.json", job)
        if job["kind"] == "animation":
            encoded = base64.b64encode(image_path.read_bytes()).decode("ascii")
            args["first_frame_base64"] = encoded
            if job["loop_intended"] or job.get("pin_end", False):
                args["last_frame_base64"] = encoded
        else:
            args["style_image_base64"] = base64.b64encode(
                (PACK / "inputs" / (job["style_actor"] + ".png")).read_bytes()).decode("ascii")
        save(folder / "submission_started.json", {"state": "submission_attempted_no_blind_retry"})
        response = c.call_tool(job["tool"], args)
        save(receipt, response)
        texts, _ = extract_texts_and_images(response)
        text = "\n".join(texts)
        print(job["name"], text[:1300], flush=True)
        if "rate limit exceeded" in text:
            print("Server queue full; wait for accepted jobs before submitting more.", flush=True)
            break
        count += 1
        if limit and count >= limit:
            break


def poll() -> None:
    c = PixelLabMCPClient(load_token())
    for job in read(PACK / "plan.json")["jobs"]:
        folder = PACK / "jobs" / job["name"]
        receipt = folder / "submission.json"
        if not receipt.exists() or (folder / "downloaded.json").exists():
            continue
        texts, _ = extract_texts_and_images(read(receipt))
        match = re.search(r"(?:job_id|id): ([0-9a-f-]{36})", "\n".join(texts))
        if not match:
            print(job["name"], "not queued", flush=True)
            continue
        job_id = match.group(1)
        response = c.call_tool("get_image", {"job_id": job_id})
        texts, _ = extract_texts_and_images(response)
        text = "\n".join(texts)
        save(folder / "status.json", {"job_id": job_id, "text": text})
        if "status: completed" not in text:
            print(job["name"], text[:160], flush=True)
            continue
        n = job["arguments"].get("frame_count", 0) + 1
        frame_folder = folder / "frames"
        frame_folder.mkdir(exist_ok=True)
        def download_frame(i: int) -> None:
            target = frame_folder / f"frame_{i:03d}.png"
            if target.exists():
                return
            url = f"https://api.pixellab.ai/mcp/images/{job_id}/download?index={i}"
            with urllib.request.urlopen(url, timeout=60) as stream:
                target.write_bytes(stream.read())
        with ThreadPoolExecutor(max_workers=4) as executor:
            list(executor.map(download_frame, range(n)))
        if job["kind"] == "image":
            shutil.copyfile(frame_folder / "frame_000.png", PACK / "inputs" / (job["actor"] + ".png"))
        save(folder / "downloaded.json", {"job_id": job_id, "frames": n})
        print(job["name"], "downloaded", n, flush=True)


def build() -> None:
    from PIL import Image, ImageDraw, ImageStat, ImageChops

    report = []
    decisions_path = PACK / "review_decisions.json"
    decisions = read(decisions_path) if decisions_path.exists() else {}
    groups = {"heroes": [], "enemies": [], "props": []}
    for job in read(PACK / "plan.json")["jobs"]:
        folder = PACK / "jobs" / job["name"]
        if not (folder / "downloaded.json").exists():
            report.append({"name": job["name"], "status": "not_downloaded"})
            continue
        frames = [Image.open(p).convert("RGBA") for p in sorted((folder / "frames").glob("*.png"))]
        size = frames[0].size
        assert all(im.size == size for im in frames), job["name"]
        assert all(im.getchannel("A").getbbox() for im in frames), job["name"]
        cols = 4
        sheet = Image.new("RGBA", (size[0] * cols, size[1] * ((len(frames) + cols - 1) // cols)))
        for i, im in enumerate(frames):
            sheet.alpha_composite(im, (i % cols * size[0], i // cols * size[1]))
        sheet.save(folder / "sheet.png")
        save(folder / "sheet.json", {"cell_size": size, "columns": cols, "frame_count": len(frames),
                                    "includes_original_input_at_index_0": job["kind"] == "animation",
                                    "recommended_runtime_mirror": "flip_h", "preview_fps": 12,
                                    "loop_intended": job.get("loop_intended", False)})
        review_frames = []
        for im in frames:
            preview = Image.new("RGB", (512, 280), "#1e1b4b")
            draw = ImageDraw.Draw(preview)
            draw.text((8, 4), job["name"] + " | LEFT: mirrored   RIGHT: original", fill="#fff4dc")
            preview.paste(im.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (0, 24), im.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
            preview.paste(im, (256, 24), im)
            review_frames.append(preview)
        if len(frames) > 1:
            review_frames[0].save(REVIEW / (job["name"] + ".gif"), save_all=True,
                                  append_images=review_frames[1:], duration=83, loop=0,
                                  disposal=2, optimize=False)
        review_frames[0].save(REVIEW / (job["name"] + ".png"))
        entry = {"name": job["name"], "status": "downloaded", "frames": len(frames), "size": size,
                 "unique_frames": len({hashlib.sha256(im.tobytes()).hexdigest() for im in frames}),
                 "transparent": all(im.getchannel("A").getextrema()[0] == 0 for im in frames),
                 "alpha_bounds": [im.getchannel("A").getbbox() for im in frames]}
        report.append(entry)
        if job["kind"] == "animation" and decisions.get(job["name"], {}).get("status") != "rejected":
            group = "heroes" if job["actor"] in ["ah_ying", "hua_ling", "xing_chuan", "tong_hu"] else (
                "props" if job["actor"] in ["street_lamp", "crystal", "chest", "firefly", "dandelion"] else "enemies")
            groups[group].append((job["name"], frames))
    for group, clips in groups.items():
        if not clips:
            continue
        columns = 4
        overview = []
        for tick in range(17):
            canvas = Image.new("RGB", (columns * 192, ((len(clips) + columns - 1) // columns) * 216), "#1e1b4b")
            draw = ImageDraw.Draw(canvas)
            for i, (name, frames) in enumerate(clips):
                im = frames[tick % len(frames)].resize((192, 192), Image.Resampling.LANCZOS)
                x, y = i % columns * 192, i // columns * 216
                draw.text((x + 5, y + 4), name, fill="#fff4dc")
                canvas.paste(im, (x, y + 24), im)
            overview.append(canvas)
        overview[0].save(REVIEW / (group + "_overview.gif"), save_all=True,
                         append_images=overview[1:], duration=83, loop=0, disposal=2)
        overview[8].save(REVIEW / (group + "_overview.jpg"))
    save(PACK / "validation.json", report)
    save(REVIEW / "validation.json", report)
    print("Built previews for", sum(r["status"] == "downloaded" for r in report), "jobs")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["prepare", "submit", "poll", "build"])
    parser.add_argument("--limit", type=int, default=0)
    parser.add_argument("--pillow-path", type=Path)
    args = parser.parse_args()
    if args.pillow_path:
        sys.path.insert(0, str(args.pillow_path))
    if args.command == "submit":
        submit(args.limit)
    else:
        {"prepare": prepare, "poll": poll, "build": build}[args.command]()


if __name__ == "__main__":
    main()
