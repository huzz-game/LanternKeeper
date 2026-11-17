# Combined Boss-slot and independent crystal timer candidate

The two reviewed patches were applied in order to a separate snapshot: warning slots `9205602`, then crystal behavior-timer separation `51010fe`, on base `cca4deefa219392ba9c75681fb4ea1a5775775ee`. Production code scope is exactly `night_world.gd`, `shadow_enemy.gd`, and `world_mover.gd`; existing UID companions are unchanged. No camera, HUD, art, radius, balance or natural-chain changes are included.

`overlay/` contains the authorized minimal integration payload; `minimal_files.json` pins all 16 files (three production scripts and three existing UID companions; six formal test/helper/fixture files and four engine-generated new GDScript UIDs). `combined.patch` is the reviewable diff against the frozen base. Reverse patch applicability and exact snapshot/overlay content equality were checked.

Formal tests are under `res://tests/`, with no `res://tools/` dependencies:

- `boss_test_helper.gd`: non-test-prefixed shared setup and lifecycle helpers.
- `test_boss_warning_slots.gd`: 8 new slot requirements plus 4 migrated original lifecycle/pool regressions. The latter explicitly use the original crystal map fixture. No incorrect-position characterization was migrated.
- `test_crystal_timers.gd`: 5 timer requirements plus the original 600-tick worm test body, unchanged and hash-checked.
- `fixtures/boss_warning_obstacle.tscn`: real fixed obstacle scene.
- `fixtures/boss_warning_capture.tscn` and `.gd`: inherited argument-capture fixture, not graphical evidence.

Import generated the four genuine new `.gd.uid` files. Both new scenes passed `inspect_scene` with correct inheritance, paths and zero configuration warnings. Final validation: formal slot suite 12/12; formal timer/worm suite 6/6; original production Boss 7/7, obstacle/collision 9/9 and pool 2/2, totaling **36 distinct selected regressions**. All passed with zero errors/timeouts/risky cases/orphans. Full project strict validation (including lint and scene checks) passed with zero errors/warnings. Earlier focused/migration-stage passes remain in the archive but are not double-counted. This does not claim every unrelated repository test was rerun.

Evidence: `docs/reviews/2026_11_18_boss_combined_validation`. Separate actual graphical warning evidence is preserved in `51010fe`; the coordinator visually reviewed all four v3 frames. v2/v3 camera framing and the independent camera-boundary issue remain documented. Fixture zoom 1.0 is not part of this payload.

The coordinator authorized applying this payload after its gates. Integration must copy only these paths, preserve concurrent camera/UI work, and verify committed Git blob hashes against `minimal_files.json`. Natural-chain history stays immutable. Because the timer fix changes cave gameplay, final-version ten-depth acceptance requires a new explicitly versioned QA protocol and release freeze; old earned wins cannot substitute.
