# Original 600-tick worm failure: sampled cause

This is one diagnostic gameplay execution of the unchanged original 600-tick expectation from `0fb6798`, on frozen production `cca4deefa219392ba9c75681fb4ea1a5775775ee`, independent of the warning-slot repair. Seed 8821, crystal map, depth 8, the same flower position, initial worm offset, hero position, timestep, loop bound and assertions were retained. All 1276 original inputs still matched their hashes. An inherited field only counts erosion calls before invoking the original implementation; the test adds read-only sampled state.

The first instrumentation preflight warned that the inherited `@tool` field subclass lacked `@tool`. That complete preflight and exact instrumentation are preserved under `instrumentation_v1_preflight_failure/`; no gameplay test ran then. Adding the annotation to the diagnostic subclass yielded a clean scene inspection. The subsequent single diagnostic test reproduced the final assertion failure: **1 failed, 0 errors/timeouts, 0 orphans**. The earlier baseline failure remains unchanged.

| Sample | Worm position | Distance to flower | In flower | behavior_left | erode calls |
|---|---|---:|---|---:|---:|
| Before selection | (48, 144) | 96 | false | 0 | 0 |
| 60 ticks | (98.00008, 144) | 45.99992 | false | 0.6 | 0 |
| 120 ticks | (143.00017, 144) | 0.99983 | true | 0.2 | 0 |
| 600 ticks | (144.25017, 144) | 0.25017 | true | 0.6 | 0 |

Flower and selected target are (144, 144), grid cell (36, 36). At the final sample flower progress is 1.0 and it remains present. Every recorded endpoint clearance is true, `blocked=false`, wall normal (0,0); the worm is already in the flower cell by tick 120. Its age advances to ten seconds. Physics-frame counter remains 8 and field clock stays zero during this synchronous test, but movement arrives successfully. The original assertion is not failing because the worm never reached the flower or because flower removal waits on the visual clock.

The frozen source explains the zero erosion calls. At the **start** of each world tick, the worm branch checks `behavior_left <= 0` to retarget/erode, then resets it to 1.0. Later `enemy.tick(delta, ...)` decrements that same field. Immediately afterward, the crystal-map non-Boss branch checks `behavior_left <= 0` and resets it to 0.6. When the decrement crosses zero, that later branch consumes the expiry before the next worm check can observe it. The sampled 0.2/0.4/0.6 cycle and zero erosion despite arrival agree with this shared-timer conflict. `source_excerpts.json` retains line-numbered frozen logic and hashes.

The diagnosis is a production behavior-timer conflict in the cave path, not merely the test's clock pacing. It also warrants checking other non-Boss behaviors sharing `behavior_left`, such as scissors. This archive contains no production fix or changed assertion. A separately authorized timer-separation candidate must retain this failed evidence, show the original expectation passing unchanged, and test cave probe cadence, worm retarget/erosion, scissors behavior and pool reset independently.
