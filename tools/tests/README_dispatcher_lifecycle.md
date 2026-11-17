# Dispatcher inherited-scene shutdown regression

Verified with Godot 4.7.2 stable on Windows, 2026-11-17.

## Cause and scope

A resource-loading order defect is reproducible without the game, autoloads, or the
scene-operation implementation. A PackedScene inherits a base scene and overrides
its script with a derived GDScript that accesses static state. If the base scene
loads before the derived script, an unrelated preloaded script that references its
own static state can remain referenced at engine shutdown. In the production
project the reported leftovers were `utils.gd` and `SeededRng.gd`; they are symptoms
of that loading-order path, not evidence that gameplay leaked a live RNG instance.

The standalone repro is retained under
`build/reports/dispatcher_lifecycle/minimal_project/`. It contains only a small
project.godot, a base/derived script and scene pair, a five-line helper with a static
boolean and a function returning it, and a deferred SceneTree loader. No production
code or autoload is needed. On the tested engine it reports the helper GDScript and
its native class reference at shutdown (2 objects, 1 resource). Loading only the
base scene or loading the derived script before its PackedScene exits cleanly.

## Experiments

Raw verbose logs, including all original errors and warnings, are retained in
`build/reports/dispatcher_lifecycle/`.

| Experiment | Result on tested engine |
| --- | --- |
| Original inspect_scene, properties false/true, configuration false/true, twice each | 8/8 leak 6 objects / 2 scripts |
| Release operation reference before quit | Same leak |
| Wait one or two frames; defer quit | Same leak |
| Minimal SceneTree loader, original inherited touch scene | Same leak; dispatcher not required |
| Load original derived script directly | Clean |
| Probe-only removal of static state | Clean; production source unchanged |
| Probe-only @static_unload or CACHE_MODE_IGNORE | Same leak |
| Load declared derived script before scene | Clean |
| No-autoload minimal project, inherited/static | Leak 2 objects / helper script |
| No-autoload project, base only or script preloaded first | Clean |
| Old dispatcher against new regression tests | Three failing subcases, no test errors |
| Fixed dispatcher against five regression methods | All pass |
| Fixed inspect_scene on actual touch scene, properties false/true | Both clean |
| Fixed scene_batch instancing actual touch scene into disposable host | Clean |

## Workaround

The dispatcher preloads only GDScripts declared by `scene_path` and
`instance_scene_path` inputs, including those inside scene_batch actions. Within
each declared resource dependency graph, scripts are loaded before nested scenes
or resources, and kept referenced through execution. A visited set prevents
cycles. This does not instantiate scenes, invoke gameplay callbacks, scan the
project or global class list, change production scripts, filter diagnostics, or
sleep. Script static initialization occurs when those declared scripts load, as
it would during the requested operation. Unrelated malformed scripts are ignored.

This is a targeted tool workaround, not a claimed engine-level fix. Keep the
regression tests when upgrading Godot, and revisit the workaround once the engine
can run the retained minimal reproduction without it.

## Regression command

```powershell
$env:GODOT_BIN = "D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
python -m unittest tools.tests.test_dispatcher_lifecycle -v
```

The tests create a disposable project without autoloads; APPDATA, LOCALAPPDATA and
XDG paths are isolated. Every process has a 25-second timeout. Tests cover inherited
and plain scenes, static state, property inspection modes, scene_batch, malformed
unrelated scripts, and the original nonzero failure behavior for missing scenes.
The uid_utils .gdignore fix is independent and was not modified.

## Whole-project validation follow-up

`check_project` has no `scene_path` argument, so its full scan previously missed
the declared-script warmup and reproduced 6 objects / 2 scripts at shutdown even
with the touch scene's resource declarations corrected. A scoped warmup now uses
the same `.gdignore`-aware scene inventory as the requested scan. It collects the
script declarations across all those scenes before loading any scripts, resolves
their top-level GDScript inheritance chains, and loads derived declarations before
their bases. It then warms the remaining scene dependencies and holds references
through the scan. A separate root consuming the same base can defeat root-by-root
traversal; that case is explicitly covered. The class-name metadata is used only
to resolve an already-declared script's ancestor; unrelated class files are not
opened or loaded.

The suite now has nine passing methods, including full scan, shared bases, a requested subtree
with unrelated malformed resources outside it and beneath `.gdignore`, and an
invalid declared script that must still fail. Test processes also isolate
TEMP/TMP/TMPDIR. No game-specific paths, global script scan, diagnostic suppression,
or scene instantiation were added to the warmup.

Frozen real-project evidence is retained under
`build/reports/qa_import_diagnosis_20261117/`: `full_check_verbose.log` reproduces
the 6/2 failure, `full_check_touch_held.log` is the diagnostic control, and
`inheritance_order_full_check.log` verifies the final implementation over 313 files
and 79 instantiated scenes with no raw warnings, errors or leaked instances.

## Scene save preserves ownership and inheritance

`test_scene_save_preservation.py` reproduces a separate save defect: opening a
PackedScene with runtime instantiation state discards its editor provenance.
Repacking then serializes child-owned defaults and persistent internal signals
as host overrides, and flattens an inherited root. The scene editor now opens an
existing scene with `GEN_EDIT_STATE_MAIN` and adds a new PackedScene instance with
`GEN_EDIT_STATE_INSTANCE`. No connection-removal filter or child-scene mutation is
used.

Three regressions failed before this change and pass afterward. They verify
repeated host saves, exactly one child callback and one host callback per emitted
signal, propagation of later child text/style changes, preservation of an explicit
host override, and preservation of the root's base scene plus subsequent base
property changes. Combined with the lifecycle suite, all 12 tests pass. Logs:
`scene_save_before.log`, `scene_save_after.log`, and
`combined_tool_regressions.log` in the same QA evidence directory above.
The expanded shared-base cases and real-project repeat are recorded in
`shared_base_tool_regressions.log` and `inheritance_order_full_check.log`.
The unsuccessful owner-resource graph ordering probe is retained separately as
`shared_base_full_check.log`; its 6/2 diagnostics were not accepted or filtered.


## Nested instance overrides

Editor instantiation state alone does not preserve hand-authored descendant
properties when their scene lacks an editable-instance marker. Opening a scene
now restores the necessary editable provenance only for ancestor instances of
node paths actually serialized in that host. `configure_node` and
`configure_control` similarly mark only instance boundaries containing their
specific target; a direct instance-root edit needs no marker. Sibling instances
remain unchanged. Tests cover repeated saves, external style references, new
nested properties, two instance boundaries, layout configuration, and propagation
of subsequent untouched child defaults.

Diagnostic evidence is under `build/reports/qa_nested_save_diagnosis_20261117/`.
The original three-case reproduction fails; adding only `[editable path="Child"]`
makes both nested override cases pass. The third case is separate: Godot 4.7.2
`PackedScene.pack()` copies an instanced child's local `ViewportTexture` into its
host even with editor state enabled. All four edit-state modes reproduce it.
The retained reload probe still resolves the texture against `Map/SubViewport`,
so this minimal case does not prove a rendering failure. This follow-up does not
strip texture overrides or claim that local-resource serialization is fixed.

The final combined lifecycle/save suite passes all 16 cases, and project validation
has no errors or warnings. `viewport_base_change.log` demonstrates a real remaining
risk: rename the child's viewport and update its own texture path, and an untouched
host inherits that change, while a previously packed host retains the stale path
and reports an invalid node path. Existing same-version rendering still works in
the minimal fixture; subsequent child-default propagation is what fails here.


## Local ViewportTexture provenance

The follow-up repair tracks original host properties from its SceneState and all
explicit `properties`/`indexed_properties` writes in the current editor operation.
It never removes a serialized texture field by text filtering. Before pack, only
an unclaimed local ViewportTexture still matching its inherited source receives
the canonical source reference temporarily; the editing instance is restored
immediately after pack. Outer instance overrides take precedence over deeper
child defaults. Explicit host overrides remain explicit even when their value
happens to equal the old default.

`test_viewport_texture_preservation.py` covers base viewport renames, old and new
host overrides, indexed edits (including a write equal to the default), newly
instantiated children, and an inherited root. The baseline fails the unmodified
host case while preserving the intentional overrides. Regression output is kept
in the same nested-save diagnosis evidence directory.

Verified follow-up: all 24 lifecycle, nested-save, and viewport tests pass in
`viewport_after.log`. The saved disposable copy of the real result scene retains
87 nodes, 13 connections, and all 8 external slot style overrides, with no host
ViewportTexture subresource. `viewport_result_inspect.log` reports zero warnings;
`viewport_project_validate.json` records clean full-project validation. Production
result scenes were not edited by this verification.
