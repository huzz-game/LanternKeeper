# Upgrade rank assets and integration

2026-11-18. The approved five-level exception is represented by five atlas-backed
gold/brown gems. This is a UI correction, not a change to rank progression.

- `raster_verified/tests.log`: 3 tests, 31 assertions; actual rank 3, awakened 5,
  exact texture identity, tooltip/accessibility, non-ranked choice hiding and
  existing selection/reroll/disabled contracts.
- `raster/validate.log`: 94 scenes, zero errors/warnings at that live revision.
- `raster_verified/smoke.log`: independent rank scene, card and upgrade overlay
  all run with fuzz. Inspection logs show the five child pips and correct nesting.
- `typed_fixture_verified`: actual main application, isolated user data,
  Compatibility/ANGLE, Dummy audio, 1280x720 and 1920x1080. Each captures seeded
  choices and explicit rank 1/3/awakened display data. These are fixtures, not
  naturally earned upgrades. Normal application quit, zero engine diagnostics.
- `typed_fixture_verified/main.log`: main scene 300-frame runtime check.

The original `capture_1280x720.log` failed on an untyped helper array; the first
raster tests also caught an untyped lens test array. Both raw failures remain.
Explicit `Array[Dictionary]` inputs fixed the helpers; production APIs were not
relaxed. The final capture helper is included for reproducibility.

The generated PNG is copied unchanged from built-in image_gen. Full prompt,
reference/output hashes and atlas coordinates are in
`ui/level_up/reference_upgrade/art/rank_pips_manifest.json`. No current screenshot
was substituted for the approved original reference.

Full-image comparison explicitly fits the original 1376x768 reference into the
1280x720 viewport with letterboxing; no masks, registration or threshold changes.
MAE **45.019809**, SSIM **0.388854**, coverage **100%**, **mismatch**. Different
world and card data remain visible and counted. This is not visual acceptance.

Raw files in `raw_manifest.json` are byte-preserved with `.gitattributes`.
Checks used the live shared project with isolated user data, not a frozen full
source tree. The subsequent combined release gate must use a fresh snapshot.
