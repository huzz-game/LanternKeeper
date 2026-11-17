# Map-frame production gates — locally approved

Root personally reviewed all eight phase-B screenshots and approved the map-frame
correction. The original 3px shadow is retained. Full-page visual acceptance
remains FAIL; this is not a claim of complete UI reproduction or release readiness.

## Phase A: frozen-script equivalence

`minimal_equivalence_2c191ed1` uses the old frozen GD and the trimmed 27-file set.
All four selected direct-rim frames are exactly equal in every RGBA value, all
exports match byte-for-byte, and the remaining nine nodes, outer geometry,
equipment and 4096-cell data are identical. Removing the hidden Shadow and its
unused assets has no pixel effect. The production border_color is preserved with
all border widths zero; that sole inactive StyleBox difference is explicitly
recorded, rather than silently changing the original property.

## Phase B: current production integration

`production_gate_11bdd400` is based on a22626aa991a0a57d6af66af82654952979ab28a,
including root's independently accepted empty-PhotoStatus focus fix.

- Full lint and strict validation: 0 errors, 0 warnings; 96 scenes instantiated.
- Result view tests: 10 passed. The initial selector excluded the three data
  tests; those were then run separately and all passed. Total: 13 unique tests,
  without changing source, hiding the original log or repeating the view tests.
- Standalone result F6: 120 frames without script errors. Result and new prefab
  scene smoke/fuzz both passed.
- Eight actual engine frames: victory, saved defeat, save failure and revive at
  1280×720 and 1672×941. All nine node geometries, map/equipment data and all eight
  776×480 rectangular exports pass the frozen checks.
- All 27 tested source files still match the prepared hashes. Engine-generated
  shader UID: `uid://bp8b6b0en07n7`.

The old-script A comparison remains strict; the accepted focus change is only in
B. These are controlled result-page fixtures with real complete BloomField data,
not natural gameplay victory or release evidence. Long feedback truncation and
the placeholder Photo icon remain separate work.

## Original-reference comparisons

The unchanged visual_compare tool generated full reports, difference images,
overlays and region metrics at 1672×941. No crop, registration, color adjustment,
exclusion mask or threshold relaxation was used.

| Reference state | MAE | Strict full-page result |
| --- | ---: | --- |
| Victory | 29.32474339 | FAIL |
| Save failure | 30.77727362 | FAIL |
| Revive | 30.31210901 | FAIL |

Metrics are not completion percentages. Saved defeat has no separate approved
reference here and is not falsely compared to another state's design.

## Production application and provenance

Root authorized the exact 27 files plus the actual generated shader UID after
review. `production_manifest.json` records these 28 hashes. The original frozen
shader comment is deliberately unchanged; any comment cleanup must be separate.
A scoped `.gitattributes` preserves the nine tested CRLF scene/material byte
streams instead of normalizing them during Git staging. This metadata does not
change engine behavior. No diagnostic assets, replacement shadow or Photo icon
are included. Asset source/AI disclosure is registered in `docs/asset_licenses.md`.

`file_hashes.json` records the original 107 raw/preparation evidence files. Their
bytes are preserved with `* -text`; supplemental review/application records are
separate. All original failure archives remain intact. No further Godot call was
made after releasing the A/B engine window.
