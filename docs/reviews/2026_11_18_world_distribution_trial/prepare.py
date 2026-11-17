"""Prepare a distribution-only world candidate from committed runtime resources."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
from release_gate import ROOT_FILES, ROOT_RESOURCE_SUFFIXES

REV = "07314cd"
RUNTIME = {"addons", "autoloads", "core", "components", "entities", "weapons",
           "upgrades", "stages", "game", "ui", "assets", "localization", "tests"}
HELPERS = {"tools/capture_world_view.gd", "tools/capture_world_view.py",
           "tools/release_gate.py", "tools/.gdignore",
           ".agents/skills/godot/scripts/utils/uid_utils.gd",
           ".agents/skills/godot/scripts/utils/uid_utils.gd.uid"}
SHADER = "assets/shaders/living_meadow.gdshader"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    target = OUT / "source"
    if target.exists():
        raise RuntimeError("Refuse to replace an existing candidate")
    revision = subprocess.check_output(["git", "rev-parse", REV], cwd=ROOT).decode().strip()
    rows = subprocess.check_output(["git", "ls-tree", "-r", "-z", revision], cwd=ROOT)
    manifest = {}
    pipe = subprocess.Popen(["git", "cat-file", "--batch"], cwd=ROOT,
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    for row in rows.split(b"\0"):
        if not row:
            continue
        header, rawpath = row.split(b"\t", 1)
        mode, kind, oid = header.split()
        path = rawpath.decode()
        parts = Path(path).parts
        if kind != b"blob" or mode == b"120000":
            continue
        wanted = (parts[0] in RUNTIME or path in HELPERS or
                  (len(parts) == 1 and (path in ROOT_FILES or Path(path).suffix in ROOT_RESOURCE_SUFFIXES)))
        if not wanted or "_source" in parts:
            continue
        pipe.stdin.write(oid + b"\n")
        pipe.stdin.flush()
        size = int(pipe.stdout.readline().split()[2])
        data = pipe.stdout.read(size)
        assert pipe.stdout.read(1) == b"\n"
        file = target / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(data)
        manifest[path] = {"bytes": size, "sha256": digest(data)}
    pipe.stdin.close()
    assert pipe.wait() == 0
    original = (target / SHADER).read_bytes()
    text = original.decode()
    # Preserve all material uniforms, textures, lighting and flower-mask operations.
    start = text.index("vec4 ground_leaf_sample(")
    stop = text.index("\nvoid vertex()", start)
    original_function = text[start:stop]
    candidate_function = original_function.replace(
        "vec2 patch = floor(point / cell_size);",
        "// Offset whole rows without deforming the sprite's local coordinates.\n"
        "\tfloat row = floor(point.y / cell_size);\n"
        "\tvec2 shifted = point - vec2(scatter_hash(vec2(row, variant + 83.0)) * cell_size, 0.0);\n"
        "\tvec2 patch = floor(shifted / cell_size);")
    candidate_function = candidate_function.replace(
        "vec2(seed, other) * (cell_size - inset * 2.0)",
        "vec2(scatter_hash(patch + 47.0), other) * (cell_size - inset * 2.0)")
    candidate_function = candidate_function.replace(
        "fract(point / cell_size)", "fract(shifted / cell_size)")
    candidate_function = candidate_function.replace(
        "float band = 0.5 + 0.5 * sin(patch.x * 0.73 + sin(patch.y * 0.47) * 1.7);\n"
        "\tfloat present = step(scatter_hash(patch + 137.0), mix(0.32 + band * 0.23, 0.90, variant));",
        "// Stable large-scale density creates clearings and groups, not horizontal bands.\n"
        "\tvec2 group_point = (patch + 0.5) * cell_size / 220.0;\n"
        "\tvec2 group_cell = floor(group_point);\n"
        "\tvec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(group_point));\n"
        "\tfloat band = mix(\n"
        "\t\tmix(scatter_hash(group_cell), scatter_hash(group_cell + vec2(1.0, 0.0)), blend.x),\n"
        "\t\tmix(scatter_hash(group_cell + vec2(0.0, 1.0)),\n"
        "\t\t\tscatter_hash(group_cell + vec2(1.0)), blend.x), blend.y);\n"
        "\tfloat group_density = smoothstep(0.25, 0.75, band);\n"
        "\tfloat probability = mix(mix(0.08, 0.78, group_density),\n"
        "\t\tmix(0.72, 1.0, group_density), variant);\n"
        "\tfloat present = step(scatter_hash(patch + 137.0), probability);")
    assert candidate_function != original_function and "float probability" in candidate_function
    candidate = (text[:start] + candidate_function + text[stop:]).encode()
    (OUT / "baseline.gdshader").write_bytes(original)
    (OUT / "candidate.gdshader").write_bytes(candidate)
    (target / SHADER).write_bytes(candidate)
    payload = {"revision": revision, "runtime_files": manifest,
               "change": {"path": SHADER, "before": digest(original), "after": digest(candidate)},
               "scope": "Leaf distribution only: stagger rows, decorrelate width and x, coarse density. Two texture samples unchanged.",
               "engine_started": False, "production_changed": False}
    (OUT / "preparation.json").write_text(json.dumps(payload, indent=2), encoding="utf-8")
    print(json.dumps({"source": str(target), "files": len(manifest), "change": payload["change"]}))


if __name__ == "__main__":
    main()
