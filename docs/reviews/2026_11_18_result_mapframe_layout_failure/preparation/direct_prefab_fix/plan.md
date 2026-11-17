# Direct prefab edit: offline preparation only

Source: known-correct `layout_trial_ebde35e3/fixed_rim/source_scene.tscn` and the
nine-line explicit-layout prefab. Both stages have no nested FrameDecoration
child overrides in the host. No dispatcher source is changed.

Complete stage differences are in `host.diff` and `frame_overlay.diff`:

1. Host MapFrame StyleBox `shadow_size = 3` -> `shadow_size = 0`, disabling the
   old shadow exactly as in the preceding authorized experiment.
2. In the prefab itself, `Shadow.visible = false` -> `true`.

All other bytes are unchanged, including all anchors, offsets, metal textures,
coverage masks, shader parameters, reference images and thresholds. Source
hashes and strict substitutions are in `manifest.json` and preparation script.
Text patch is the root-approved workaround for the demonstrated lossy nested
save; this is static scene data, not runtime layout construction.

Pending next released engine window: lint, import, inspect both host and prefab
for each stage, then four frames per stage and the unchanged ten-node geometry
checker. Reuse prior baseline. Outer geometry, slots, 4096-cell progress, world
coverage and exact 776×480 export bytes must match the frozen baseline. Stop on
true geometry, visual, shader or script failure; do not relax checks.

## Serialization defect evidence

The archived `layout_trial_ebde35e3` provides the executed reproduction: start
from `fixed_rim/source_scene.tscn` and its prefab, apply the exact two-action
`apply_fixed_shadow.json` through the frozen dispatcher, save, reload and capture
all ten nodes. `fixed_shadow/source_scene.tscn` gains `anchors_preset` child
overrides; Shadow and the four edge offsets become zero on reload, while four
corners keep their positions. The trace and screenshots prove the failure.

For independent tool repair, reduce this to one host instance and one prefab
with an anchored hidden Shadow and a horizontal edge, both with nonzero offsets.
Toggle only Shadow.visible through configure_node, reload and compare offsets.
That reduced fixture has NOT yet been executed; do not present it as a verified
minimal reproduction or assume which pack/save path causes the loss. Do not
apply an old GEN_EDIT_STATE fix; this tool already uses GEN_EDIT_STATE_MAIN and
editable instance provenance. The original failing workflow remains archived.
