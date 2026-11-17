# Combined candidate final gates

The isolated combined snapshot applies warning-slot `9205602` and crystal-timer `51010fe` to frozen production `cca4deefa219392ba9c75681fb4ea1a5775775ee`. Its three production scripts and formal regression payload are pinned in `minimal_files.json`; all inputs are pinned in `input_manifest.json`. Existing script UIDs remain unchanged and four new formal test/helper scripts received real engine-generated UIDs.

After the approved migration, final passing suites are `final_formal_slots` (12: eight new slot tests plus four unchanged-assertion lifecycle/pool cases), `final_formal_timers` (six: five timer tests plus the original unchanged worm body), `original_boss` (seven), `original_collisions` (nine), and `original_pool` (two). Total: **36 distinct selected tests**, zero failures, runtime errors, timeouts, risky cases or orphans. Earlier reports and standalone runs of the four migrated cases are retained as history, not counted again.

Both new fixture scenes were inspected with correct inherited base/root/nesting and zero configuration warnings. Full strict project validation passed before and after the final test migration, with zero errors and zero warnings, including lint. The original 600-tick worm function body was hash-checked unchanged. No old bad-position characterization expectation is included in the formal suites.

Every engine process was sequential within this task, used isolated short userdata and finite bounds. No performance claim is made. Actual warning graphics and the earlier failures are preserved in separate archives. The coordinating reviewer approved the v3 four-frame warning/foot-position correspondence; the production camera-boundary fix is independently owned and not part of this source snapshot.

These are the requested candidate gates, not a final integrated release/visual/natural-progression acceptance. The coordinator authorized the minimal production apply after these results; committed production payload hashes must be checked separately.
