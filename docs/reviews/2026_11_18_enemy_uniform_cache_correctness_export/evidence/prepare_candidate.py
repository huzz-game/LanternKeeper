"""Prepare source-only candidate from a pinned commit; never run Godot."""
from pathlib import Path
import difflib
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]
BASE = "cca4deefa219392ba9c75681fb4ea1a5775775ee"
TARGET = "entities/enemies/shadows/shadow_enemy.gd"


def read_git(path: str) -> bytes:
    return subprocess.check_output(["git", "show", f"{BASE}:{path}"], cwd=REPO)


original = read_git(TARGET)
source = original.decode("utf-8")
replacements = [
    ("var _reveal: float = 0.0\n",
     "var _reveal: float = 0.0\n"
     "var _submitted_edge_light: float = NAN\n"
     "var _submitted_flash_amount: float = NAN\n"),
    ('\tsprite.set_instance_shader_parameter("flash_amount", 0.0)\n'
     '\tsprite.set_instance_shader_parameter("edge_light", 0.0)\n',
     '\tsprite.set_instance_shader_parameter("flash_amount", 0.0)\n'
     '\t_submitted_flash_amount = 0.0\n'
     '\tsprite.set_instance_shader_parameter("edge_light", 0.0)\n'
     '\t_submitted_edge_light = 0.0\n'),
    ('\tsprite.set_instance_shader_parameter("edge_light", _reveal)\n',
     '\tif _reveal != _submitted_edge_light:\n'
     '\t\tsprite.set_instance_shader_parameter("edge_light", _reveal)\n'
     '\t\t_submitted_edge_light = _reveal\n'),
    ('\tsprite.set_instance_shader_parameter("flash_amount",\n'
     '\t\tflash_left / 0.09 * (0.18 if Settings.reduce_flashing else 0.85))\n',
     '\tvar flash_amount: float = flash_left / 0.09 \\\n'
     '\t\t* (0.18 if Settings.reduce_flashing else 0.85)\n'
     '\tif flash_amount != _submitted_flash_amount:\n'
     '\t\tsprite.set_instance_shader_parameter("flash_amount", flash_amount)\n'
     '\t\t_submitted_flash_amount = flash_amount\n'),
]
for before, after in replacements:
    assert source.count(before) == 1, repr(before)
    source = source.replace(before, after, 1)
assert source.count("queue_redraw()") == original.decode().count("queue_redraw()")
candidate = source.encode("utf-8")
for variant, payload in [("baseline", original), ("candidate", candidate)]:
    dest = ROOT / variant / TARGET
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(payload)
    dest.with_suffix(".gd.uid").write_bytes(read_git(TARGET + ".uid"))

evidence_paths = [
    "core/pool/object_pool.gd",
    "game/night/night_world.gd",
    "components/sprite_frame_animator/sprite_frame_animator.gd",
    "entities/enemies/shadows/shadow_enemy.tscn",
    "entities/enemies/shadows/enemy_instance_flash.gdshader",
    "entities/enemies/shadows/enemy_instance_flash.tres",
    "tools/capture_reference_fixture.gd",
    "tests/test_pool_reuse.gd",
    "tests/test_enemy_identity.gd",
]
evidence = {}
for path in evidence_paths:
    payload = read_git(path)
    dest = ROOT / "evidence" / path
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(payload)
    evidence[path] = hashlib.sha256(payload).hexdigest()

patch = "".join(difflib.unified_diff(original.decode().splitlines(True),
    source.splitlines(True), fromfile="a/" + TARGET, tofile="b/" + TARGET))
(ROOT / "candidate.patch").write_text(patch, encoding="utf-8", newline="\n")
manifest = {
    "base_commit": BASE,
    "status": "offline_source_only_unvalidated",
    "changed_runtime_files": [TARGET],
    "baseline_sha256": hashlib.sha256(original).hexdigest(),
    "candidate_sha256": hashlib.sha256(candidate).hexdigest(),
    "evidence_sha256": evidence,
    "engine_executed": False,
    "performance_claim": None,
    "notes": "Not a runnable project. Copy into a full independent frozen project only after scheduling.",
}
(ROOT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
print(patch)
print(json.dumps({k: v for k, v in manifest.items() if k != "evidence_sha256"}, indent=2))
