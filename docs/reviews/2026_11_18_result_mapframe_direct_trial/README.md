# Direct-prefab map frame trial — mechanics pass, visual review pending

Run `direct_trial_f121f069`, 2026-11-18. Eight controlled UI frames and eight
rectangular PNG exports completed. The engine window was released; production
files remain unchanged. These are fixture screenshots, not natural gameplay or
release evidence.

The two static sources differ in exactly two intended places: existing MapFrame
StyleBox.shadow_size 3→0, and prefab Shadow.visible false→true. This replaces the
original shadow with the reconstructed bitmap shadow. No nested child edit/save
was performed. All other source bytes remain unchanged.

## Verified

- Lint/import/host and prefab inspections completed without diagnostics.
- Both resolutions (1280×720, 1672×941) and states (victory, save_failed) captured.
- All ten overlay nodes retain exactly equal rectangles, position, size, anchors,
  offsets and layout modes. Only Shadow visibility changes. No edge collapses.
- All 30 StyleBox storage properties are compared; only shadow_size changes 3→0.
- Outer UI geometry, equipment, 4096-cell progress/hash, full-world coverage and
  exact 776×480 exported PNG bytes match the frozen baseline.
- Four direct-rim screenshots are pixel-identical to the previous correct rim.
- Shadow replacement changes 8,710 pixels at 1280 and 15,303 at 1672, identically
  across both states. No pixel outside the actual shadow rectangle changes.

See `raw/runtime_geometry_gate.log`, `raw/runtime_style_gate.log`,
`raw/report.json` and `raw/visual_review.json` for the detailed evidence.

## Visual status remains pending / full-page FAIL

Four unchanged-threshold visual_compare runs against the immutable approved
references produce reports, diff images, overlays and region metrics. No crop,
registration, recoloring, exclusions or relaxed threshold was used.

| Stage | Victory MAE | Save-failed MAE | Full-page result |
| --- | ---: | ---: | --- |
| Direct rim | 29.59759143 | 30.77727362 | FAIL |
| Replacement shadow | 29.61004827 | 30.79502277 | FAIL |

These metrics are not completion percentages. Root must choose/approve the local
rim/shadow appearance before production adoption; passing geometry/export checks
does not establish visual consistency. Existing blank PhotoStatus focus at 1672,
long-feedback clipping at 1280 and placeholder photo glyph remain unchanged and
are outside this experiment.

`file_hashes.json` records 80 raw/preparation files with byte preservation via
`* -text`. The exact shader/art and original rejected attempts remain in the
prior map-frame archives. No production merge, whole-game final acceptance or
new feature implementation is claimed here.
