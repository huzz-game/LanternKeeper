# Map frame layout attempt — rejected

Run: `layout_trial_ebde35e3`, 2026-11-18. The batch stopped on a real geometry and
visual failure, not a checker error. Production files remained unchanged; the
engine window was released. The checker and thresholds were not weakened.

## Captured evidence

- Two old 1280×720 victory traces reproduce the collapsed corners and edges.
- Eight repaired-state screenshots cover rim/shadow × victory/save_failed ×
  1280×720/1672×941. Every capture records all ten overlay nodes' actual anchors,
  offsets, global rectangles, positions, sizes, layout modes and visibility.
- Ten rectangular 776×480 exports and the exact captured scene sources are kept.
- Lint, import, inspect and capture logs contain no script/shader errors. The
  final pure-Python geometry gate fails on the Shadow rectangle. See
  `raw/runtime_geometry_gate.log`, `raw/report.json`, and `raw/offline_review.json`.

The nine explicit layout-mode lines preserve corner placement. However, the same
dispatcher edit/save emits child `anchors_preset` overrides in the parent scene.
On reload, Shadow and all four straight-edge offsets become zero. At logical
1280, Shadow shrinks from `[51.8134,145.8134,622.3732,396.3732]` to
`[61,155,604,378]`; horizontal edges become 604×0 and vertical edges 0×378.
The actual screenshot shows missing straight edges. See
`raw/fixed_runtime_delta.json`; this remains rejected.

The four fixed-rim screenshots are pixel-identical to the previous rim-only
screenshots. All eight new captures retain baseline outer geometry, equipment,
4096-cell progress hash/full-world coverage and byte-identical PNG exports.
Those checks do not constitute visual acceptance. Prior full-screen reference
comparisons remain FAIL; no new relaxed comparison was used.

## Reproduction and next isolated approach

`raw/apply_fixed_shadow.json` is the exact executed two-action dispatcher request.
The before/after sources and runtime traces demonstrate the loss. The unchanged
tool core used in the run is under `tool_snapshot/core`; it already uses
GEN_EDIT_STATE_MAIN and editable-instance provenance. No tool fix is included.
The matching art/materials and frozen baseline are preserved in prior
`2026_11_18_result_mapframe_prepare` and `2026_11_18_result_mapframe_render_trial`
archives. A reduced independent fixture is still pending; do not claim a
validated minimal reproduction or a fully diagnosed serializer cause.

`preparation/direct_prefab_fix` holds the next OFFLINE-only two-source approach:
the correct host's existing shadow_size 3→0, plus Shadow.visible false→true in
the prefab itself. All other source bytes are unchanged; the host has no nested
overlay-child overrides. Full diffs and hashes are included. This replaces the
old shadow, rather than adding a second one. Runtime probes/checkers retain the
ten-node geometry gate and additionally compare every StyleBox storage property,
allowing only shadow_size 3→0. No new engine run has validated this preparation.

`file_hashes.json` records the 96 copied raw/preparation/tool files. Their source
bytes are preserved with `* -text`. These are controlled UI fixtures, not natural
play or release screenshots.
