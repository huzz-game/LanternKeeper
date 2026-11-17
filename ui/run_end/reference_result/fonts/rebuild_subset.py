"""Reproduce the renamed OFL title subset without modifying the upstream font."""
from pathlib import Path
import argparse
import hashlib
import json
import shutil
import subprocess
import sys

import fontTools
from fontTools.ttLib import TTFont

FONT_SHA256 = "050080d9255a86808f2945bffac582b31ef32bc36411ce29563b4961670c66f9"
OFL_SHA256 = "5e0da210fb04058a8c0087985d2d456b931c2579811a49655721d3cf0c36b6d6"
TITLES = {"victory": "黎明降临", "save_failed": "灯火暂歇", "revive": "灯火暂歇"}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-font", type=Path, required=True)
    parser.add_argument("--license", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if fontTools.__version__ != "4.68.0":
        raise RuntimeError("Reproducible build requires fonttools==4.68.0")
    if sha256(args.source_font) != FONT_SHA256 or sha256(args.license) != OFL_SHA256:
        raise RuntimeError("Upstream font or OFL differs from the reviewed source")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    command = [sys.executable, "-m", "fontTools.subset", str(args.source_font),
               "--text=黎明降临灯火暂歇", "--unicodes=U+0020-007E", "--layout-features=*",
               "--name-IDs=*", "--name-languages=*", "--no-recalc-timestamp",
               "--output-file=" + str(args.output)]
    subprocess.run(command, check=True, timeout=60)
    font = TTFont(args.output, recalcTimestamp=False)
    for record in font["name"].names:
        if record.nameID in (1, 4, 6, 16):
            value = "LanternResultSerif" if record.nameID == 6 else "Lantern Result Serif"
            record.string = value.encode(record.getEncoding())
    font.save(args.output)
    cmap = font.getBestCmap()
    coverage = {}
    for state, title in TITLES.items():
        entries = []
        for character in title:
            glyph = cmap.get(ord(character))
            if not glyph or glyph == ".notdef":
                raise RuntimeError(f"Missing {state} title character: {character}")
            entries.append({"character": character, "codepoint": f"U+{ord(character):04X}",
                            "glyph": glyph})
        coverage[state] = entries
    license_output = args.output.parent / "ofl.txt"
    if args.license.resolve() != license_output.resolve():
        shutil.copy2(args.license, license_output)
    manifest = {
        "upstream_name": "Noto Serif SC", "modified_family": "Lantern Result Serif",
        "source_url": "https://raw.githubusercontent.com/google/fonts/main/ofl/notoserifsc/NotoSerifSC%5Bwght%5D.ttf",
        "license_url": "https://raw.githubusercontent.com/google/fonts/main/ofl/notoserifsc/OFL.txt",
        "source_font_sha256": FONT_SHA256, "ofl_sha256": OFL_SHA256,
        "tool": "fontTools.subset", "tool_version": fontTools.__version__,
        "command": command, "renamed_name_ids": [1, 4, 6, 16],
        "timestamp_policy": "Preserve upstream head timestamp in subset and renamed save",
        "variation_axis": "Original weight axis retained; UI selects 650",
        "characters": "Actual three-state title text plus U+0020..007E",
        "actual_titles_cmap_coverage": coverage,
        "subset_sha256": sha256(args.output), "bytes": args.output.stat().st_size,
        "license": "SIL Open Font License 1.1; modified subset, not the original Noto distribution",
    }
    (args.output.parent / "sources.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"bytes": manifest["bytes"], "sha256": manifest["subset_sha256"],
                      "all_three_titles_covered": True}))


if __name__ == "__main__":
    main()
