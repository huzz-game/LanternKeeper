# Independent crystal probe timer fix

This candidate fixes the production timer conflict documented in `4e1ca93`, independently of warning-slot candidate `9205602`. Base is frozen `cca4deefa219392ba9c75681fb4ea1a5775775ee`. Production and natural-chain snapshots were not modified.

The two-file patch gives `ShadowEnemy` a separate `crystal_probe_left`: setup initializes 2.0, each existing tick subtracts the same delta, release resets it to 0.0, and the non-Boss cave damage probe resets it to 0.6 on expiry. Worm behavior still uses 1.0 seconds, scissors 0.7 seconds; damage calculations and the separate Boss 2.0-second root branch are unchanged. Ordinary enemies retain the original initial/cycle probe timing; for worms/scissors the intentional difference is that their own behavior can no longer steal or lose expiry to crystal detection.

Validation in a separate snapshot: new timer requirements 5/5; original worm test body and 600-tick bound unchanged, 1/1; complete original eight-test candidate 8/8; original Boss 7/7; pool 2/2; full strict validation zero errors/warnings. The worm case appears both in its focused run and the full original suite; those are repeated executions, not distinct added tests. Original failure evidence remains failed and immutable. Logs are in `docs/reviews/2026_11_18_crystal_timer_fix`.

The five added requirements cover 2.0/0.6 crystal damage cadence without resetting behavior, worm erosion and retargeting, repeated scissors cuts at 0.7, independent timer reset on pool reuse, and unchanged Boss exclusion/root behavior. `test_crystal_timers.gd` currently inherits the old helper for isolated verification; the combined integration candidate will move only required shared helpers and assertions into formal `tests/` paths, without old incorrect-position characterization expectations.

Existing script UIDs remain unchanged. No new tuning, art or scene changes are part of this patch. This fix changes actual cave gameplay, so old-version earned-chain wins are not acceptance evidence for a final version containing the fix.
