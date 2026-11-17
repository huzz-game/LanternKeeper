"""Offline-only, Git-pinned diagnostic copies. Never invokes an engine."""
from pathlib import Path
import difflib
import hashlib
import json
import re
import subprocess

OUT = Path(__file__).resolve().parent
REPO = OUT.parents[1]
COMMIT = "a8857ac897db20b95ee9377b074e51b1d50cb4ab"
VARIANTS = ("baseline", "count_only", "timed")
PROBE = "core/utils/movement_diagnostics.gd"
MOVER = "components/world_mover/world_mover.gd"
ENEMY = "entities/enemies/shadows/shadow_enemy.gd"
HERO = "entities/player/ah_ying/lantern_hero.gd"
WORLD = "game/night/night_world.gd"
SEGMENTS = ["resolve_setup", "sync_before", "native_sweep", "collision_response",
            "resolved_delta", "restore_position", "sync_restore", "parent_sync_enemy",
            "parent_sync_hero"]
COUNTERS = ["resolve_entries", "zero_motion_entries", "native_calls", "collision_hits",
            "blocked_resolves", "unblocked_resolves", "slide_iterations_total"]
ACTORS = ["enemy", "hero", "other"]


def sha(data):
    return hashlib.sha256(data).hexdigest()


def write_json(path, value):
    path.write_bytes((json.dumps(value, indent=2) + "\n").encode("utf-8"))


def inserted(lines, indent=1):
    prefix = "\t" * indent
    return prefix + "# DIAGNOSTIC_BEGIN\n" + "".join(prefix + line + "\n" for line in lines) \
        + prefix + "# DIAGNOSTIC_END\n"


def strip_insertions(text):
    return re.sub(r"^[\t ]*# DIAGNOSTIC_BEGIN\n.*?^[\t ]*# DIAGNOSTIC_END\n", "", text,
                  flags=re.M | re.S)


def one(text, old, new):
    assert text.count(old) == 1, old
    return text.replace(old, new, 1)


def hook(text):
    marker = re.search(r"^const |^@export |^var |^@onready ", text, re.M)
    assert marker
    return text[:marker.start()] + inserted([
        'const MOVE_DIAG: Script = preload("res://' + PROBE + '")'], 0) + "\n" + text[marker.start():]


def start(segment, actor="_diagnostic_actor", indent=1):
    return inserted([f"var _diag_start_{segment}: int = MOVE_DIAG.begin_span()"], indent)


def end(segment, actor="_diagnostic_actor", indent=1):
    return inserted([f"MOVE_DIAG.end_span({segment}, {actor}, _diag_start_{segment})"], indent)


def make_mover(original):
    text = original.replace("func resolve_motion(motion: Vector2) -> Vector2:",
        "func resolve_motion(motion: Vector2, _diagnostic_actor: int = 2) -> Vector2:", 1)
    opening = "\tblocked = false\n"
    text = one(text, opening, inserted([
        "var _diag_sweeps: int = 0", "MOVE_DIAG.count_event(0, _diagnostic_actor)",
        "if motion == Vector2.ZERO:", "\tMOVE_DIAG.count_event(1, _diagnostic_actor)"])
        + start(0) + opening)
    text = one(text, "\tvar remainder: Vector2 = motion\n",
        "\tvar remainder: Vector2 = motion\n" + end(0) + start(1))
    text = one(text, "\tforce_update_transform()\n\tfor index:",
        "\tforce_update_transform()\n" + end(1) + "\tfor index:")
    text = one(text, "\t\tvar collision: KinematicCollision2D = move_and_collide(\n",
        start(2, indent=2) + "\t\tvar collision: KinematicCollision2D = move_and_collide(\n")
    text = one(text, "\t\t\tremainder, false, collision_margin, true)\n",
        "\t\t\tremainder, false, collision_margin, true)\n" + end(2, indent=2) + inserted([
        "_diag_sweeps += 1", "MOVE_DIAG.count_event(2, _diagnostic_actor)",
        "if collision != null:", "\tMOVE_DIAG.count_event(3, _diagnostic_actor)"], 2) + start(3, indent=2))
    text = one(text, "\t\tif collision == null:\n\t\t\tbreak\n",
        "\t\tif collision == null:\n" + end(3, indent=3) + "\t\t\tbreak\n")
    text = one(text, "\t\tif remainder.length_squared() < 0.000001:\n\t\t\tbreak\n",
        "\t\tif remainder.length_squared() < 0.000001:\n" + end(3, indent=3)
        + "\t\t\tbreak\n" + end(3, indent=2))
    text = one(text, "\tvar resolved: Vector2 = global_position - origin\n",
        start(4) + "\tvar resolved: Vector2 = global_position - origin\n" + end(4) + start(5))
    text = one(text, "\tglobal_position = origin\n",
        "\tglobal_position = origin\n" + end(5) + start(6))
    text = one(text, "\tforce_update_transform()\n\treturn resolved\n",
        "\tforce_update_transform()\n" + end(6) + inserted([
        "MOVE_DIAG.count_event(4 if blocked else 5, _diagnostic_actor)",
        "MOVE_DIAG.count_event(6, _diagnostic_actor, _diag_sweeps)"])
        + "\treturn resolved\n")
    # Original functional statements and their order must reconstruct exactly.
    restored = strip_insertions(text).replace(
        "func resolve_motion(motion: Vector2, _diagnostic_actor: int = 2) -> Vector2:",
        "func resolve_motion(motion: Vector2) -> Vector2:", 1)
    assert restored == original
    return hook(text)


def make_actor(original, actor):
    if actor == 0:
        text = one(original, "\t\t+ knockback * delta)\n", "\t\t+ knockback * delta, 0)\n")
    else:
        text = one(original, "mover.resolve_motion(bounded)", "mover.resolve_motion(bounded, 1)")
    line = "\tmover.force_update_transform()\n"
    text = one(text, line, start(7 + actor, str(actor)) + line + end(7 + actor, str(actor)))
    restored = strip_insertions(text).replace("+ knockback * delta, 0)", "+ knockback * delta)") \
        .replace("mover.resolve_motion(bounded, 1)", "mover.resolve_motion(bounded)")
    assert restored == original
    return hook(text)


def make_world(original):
    sites = []
    function = ""
    output = []
    for number, line in enumerate(original.splitlines(keepends=True), 1):
        if line.startswith("func "):
            function = line.split("func ")[1].split("(")[0]
        elif "effective_radius()" in line:
            sid = len(sites)
            assert line.count("effective_radius()") == 1
            sites.append({"id": sid, "path": WORLD, "line": number,
                          "function": function, "expression": line.strip()})
            line = line.replace("effective_radius()", f"effective_radius({sid})")
        output.append(line)
    assert len(sites) == 7
    text = "".join(output)
    text = one(text, "func effective_radius() -> float:\n",
        "func effective_radius(_diagnostic_source: int = 7) -> float:\n"
        + inserted(["MOVE_DIAG.radius_called(_diagnostic_source)"]))
    # Counts sit inside the call: short-circuiting and original argument evaluation remain.
    restored = strip_insertions(text).replace(
        "func effective_radius(_diagnostic_source: int = 7) -> float:",
        "func effective_radius() -> float:")
    restored = re.sub(r"effective_radius\([0-6]\)", "effective_radius()", restored)
    assert restored == original
    sites.append({"id": 7, "path": WORLD, "function": "external_or_untagged",
                  "note": "Direct test/tool callers retain the original zero-argument API; aggregated here."})
    return hook(text), sites


def helper(mode):
    timed = mode == "timed"
    begin = "return Time.get_ticks_usec() if enabled else 0" if timed else "return 0"
    elapsed = "\tspan_usec[index] += Time.get_ticks_usec() - _started\n" if timed else ""
    return f'''extends RefCounted
## Diagnostic-only wall spans. No node, autoload, gameplay state, or production claim.

const MODE: String = "{mode}"
static var enabled: bool = false
static var span_usec: PackedInt64Array = PackedInt64Array()
static var span_calls: PackedInt64Array = PackedInt64Array()
static var counters: PackedInt64Array = PackedInt64Array()
static var radius_calls: PackedInt64Array = PackedInt64Array()


static func configure() -> void:
	span_usec.resize(27)
	span_calls.resize(27)
	counters.resize(21)
	radius_calls.resize(8)
	reset()
	enabled = true


static func reset() -> void:
	span_usec.fill(0)
	span_calls.fill(0)
	counters.fill(0)
	radius_calls.fill(0)


static func stop() -> void:
	enabled = false


static func begin_span() -> int:
	{begin}


static func end_span(segment: int, actor: int, _started: int) -> void:
	if not enabled:
		return
	var index: int = segment * 3 + actor
{elapsed}	span_calls[index] += 1


static func count_event(event: int, actor: int, amount: int = 1) -> void:
	if enabled:
		counters[event * 3 + actor] += amount


static func radius_called(source: int) -> void:
	if enabled:
		radius_calls[source] += 1


static func snapshot() -> Dictionary:
	return {{"mode": MODE, "span_usec": span_usec.duplicate(),
		"span_calls": span_calls.duplicate(), "counters": counters.duplicate(),
		"radius_calls": radius_calls.duplicate(), "exclusive_wall_spans": true,
		"cpu_busy_time": false, "overhead_subtracted": false}}
'''


def observer(original):
    text = one(original, "const MOVE_ACTIONS:",
        'const MOVE_DIAG: Script = preload("res://' + PROBE + '")\n\nconst MOVE_ACTIONS:')
    text = one(text, "\t_options = decoded as Dictionary\n",
        "\t_options = decoded as Dictionary\n\tMOVE_DIAG.configure()\n")
    text = one(text, "\tvar sample_started: int = Time.get_ticks_usec()\n",
        "\tMOVE_DIAG.reset()\n\tvar diagnostic_physics_start: int = Engine.get_physics_frames()\n"
        + "\tvar sample_started: int = Time.get_ticks_usec()\n")
    text = one(text, "\tvar ended: int = Time.get_ticks_usec()\n",
        "\tvar ended: int = Time.get_ticks_usec()\n\tMOVE_DIAG.stop()\n"
        + "\tvar diagnostic_steps: int = Engine.get_physics_frames() - diagnostic_physics_start\n"
        + "\tvar diagnostic_totals: Dictionary = MOVE_DIAG.snapshot()\n")
    text = one(text, '\t\t"raw": {',
        '\t\t"movement_diagnostics": diagnostic_totals,\n'
        + '\t\t"diagnostic_physics_steps": diagnostic_steps,\n\t\t"raw": {')
    text = text.replace('"release_original_exe_external_override"',
                        '"diagnostic_editor_executable_external_override"')
    text = one(text, '\tif OS.is_debug_build() or OS.has_feature("editor"):\n'
        '\t\t_failures.append("Probe requires an exported release executable")\n',
        '\tif not OS.is_debug_build() or not OS.has_feature("editor"):\n'
        '\t\t_failures.append("Diagnostic requires the pinned editor executable")\n'
        '\tif str(_options.get("diagnostic_variant", "")) != MOVE_DIAG.MODE:\n'
        '\t\t_failures.append("Diagnostic variant does not match frozen helper")\n')
    text = text.replace('Actual executable hash differs from frozen delivery package',
                        'Actual executable hash differs from pinned diagnostic engine')
    text = text.replace('RELEASE_PROFILE_', 'MOVEMENT_DIAGNOSTIC_')
    text = text.replace('## External release harness; not delivered. Runtime validation is still pending.',
        '## Independent diagnostic harness; editor executable, not production performance.')
    for function in ["_setup_stress", "_drive", "_pool_snapshot", "_sample_population",
                     "_set_action", "_release_input"]:
        pattern = rf"^func {function}\(.*?(?=^func |\Z)"
        assert re.search(pattern, text, re.M | re.S).group() == \
            re.search(pattern, original, re.M | re.S).group(), function
    return text


def main():
    roots = {v: OUT / "projects" / v for v in VARIANTS}
    assert not any(p.exists() for p in roots.values()), "Never overwrite diagnostics"
    entries = subprocess.check_output(["git", "ls-tree", "-rz", COMMIT], cwd=REPO).split(b"\0")
    denied = {".git", ".godot", "__pycache__", "node_modules", "_source", "reviews",
              "evidence", "build", "dist", "exports", ".venv"}
    manifest = {}
    excluded = []
    proc = subprocess.Popen(["git", "cat-file", "--batch"], cwd=REPO,
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    try:
        for row in entries:
            if not row:
                continue
            meta, namebytes = row.split(b"\t", 1)
            mode, kind, oid = meta.decode().split()
            name = namebytes.decode()
            if kind != "blob" or mode == "120000" or any(p in denied for p in Path(name).parts):
                excluded.append(name)
                continue
            proc.stdin.write((oid + "\n").encode()); proc.stdin.flush()
            returned, blobkind, size = proc.stdout.readline().decode().split()
            data = proc.stdout.read(int(size))
            assert returned == oid and blobkind == "blob" and proc.stdout.read(1) == b"\n"
            assert hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest() == oid
            manifest[name] = {"git_blob": oid, "sha256": sha(data), "bytes": len(data)}
            for dest in roots.values():
                path = dest / name; path.parent.mkdir(parents=True, exist_ok=True); path.write_bytes(data)
    finally:
        proc.stdin.close(); assert proc.wait(timeout=20) == 0
    originals = {name: (roots["baseline"] / name).read_text(encoding="utf-8")
                 for name in (MOVER, ENEMY, HERO, WORLD)}
    world, radius_sites = make_world(originals[WORLD])
    changes = {MOVER: make_mover(originals[MOVER]), ENEMY: make_actor(originals[ENEMY], 0),
               HERO: make_actor(originals[HERO], 1), WORLD: world}
    for variant, root in roots.items():
        if variant != "baseline":
            for name, text in changes.items():
                (root / name).write_bytes(text.encode("utf-8"))
        code = helper(variant)
        assert variant == "timed" or "Time.get_ticks_usec" not in code
        (root / PROBE).write_bytes(code.encode("utf-8"))
        patch = "".join("".join(difflib.unified_diff(originals[n].splitlines(True),
            (root / n).read_text(encoding="utf-8").splitlines(True), fromfile="a/" + n,
            tofile="b/" + n)) for n in originals)
        (OUT / (variant + ".patch")).write_bytes(patch.encode("utf-8"))
        write_json(OUT / (variant + "_manifest.json"), {
            p.relative_to(root).as_posix(): {"sha256": sha(p.read_bytes()), "bytes": p.stat().st_size}
            for p in root.rglob("*") if p.is_file()})
    source_observer = (roots["baseline"] / "tools/tests/release_profile/release_profile.gd").read_text(encoding="utf-8")
    common = OUT / "observer"; common.mkdir()
    revised_observer = observer(source_observer)
    (common / "diagnostic_profile.gd").write_bytes(revised_observer.encode("utf-8"))
    original_scene = (roots["baseline"] / "tools/tests/release_profile/release_profile.tscn").read_bytes()
    (common / "diagnostic_profile.tscn").write_bytes(
        original_scene.replace(b'path="release_profile.gd"', b'path="diagnostic_profile.gd"'))
    (OUT / "observer.patch").write_bytes("".join(difflib.unified_diff(
        source_observer.splitlines(True), revised_observer.splitlines(True),
        fromfile="a/release_profile.gd", tofile="b/diagnostic_profile.gd")).encode("utf-8"))
    write_json(OUT / "source_inventory.json", manifest)
    write_json(OUT / "excluded_paths.json", excluded)
    write_json(OUT / "measurement_contract.json", {
        "base_commit": COMMIT, "actors": ACTORS, "segments": SEGMENTS, "counters": COUNTERS,
        "array_index": "segment_or_counter * 3 + actor; radius is direct site ID",
        "radius_sites": radius_sites, "spans": "mutually exclusive within each synchronous resolve invocation",
        "not_measured": "probe bookkeeping, call/return gaps and loop scaffolding outside spans; no full CPU partition",
        "clock": "monotonic microsecond elapsed wall time, includes scheduling; not CPU busy time",
        "sample_order_proposed_not_authorized": ["baseline", "count_only", "timed", "count_only",
                                               "timed", "baseline", "timed", "baseline", "count_only"],
        "render_protocol": {"warmup_seconds": 10, "sample_seconds": 20, "timeout_seconds": 60,
                            "active": 180, "resident": 184, "seed": 1117, "resolution": [1280, 720]},
        "engine_started": False, "production_changed": False,
        "source_reconstruction": "All original statements reverse exactly before preload insertion",
        "pending": ["offline audit/lint", "engine import/parse", "behavior/state equivalence",
                    "scene inspection", "separate approved diagnostic window"]})
    print(json.dumps({"copied_git_files_per_project": len(manifest), "base_commit": COMMIT,
                      "variants": list(roots), "engine_started": False}))


if __name__ == "__main__":
    main()
