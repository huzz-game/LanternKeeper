# Original eight Boss tests through the initialized project

The revised execution preserves original entry failure `ea10556` and loads the completely unchanged `0fb6798` candidate through the existing deferred mini runner. Production is frozen `cca4deefa219392ba9c75681fb4ea1a5775775ee`. All 1276 input files matched before and after execution. User data used the independent short `lk_boss_baseline_xwh1qmpx/u2` workspace; no natural-chain input or output was touched.

The two `inspect_scene` commands each executed once, with 40-second bounds. Both report `base_scene_path=res://game/night/night_world.tscn` and zero configuration warnings. The probe overlay contains its root/script override; the obstacle overlay paths are `.`, `./RingBlocker`, `./RingBlocker/Shape`, `./RingBlocker/Footprint`. These are serialized inherited overlays, not an expanded dump of the entire base tree.

Two orchestration mistakes are retained transparently: the first wrapper expected a generic check report instead of the dispatcher's scene object; the second comparison omitted the explicit `./` prefix. Their stopped-state JSON files and original logs remain in this archive. Both were corrected by reading the already completed output, with no repeated engine execution and no changed scene. The normalized comparison only strips the explicit relative-root prefix; raw paths remain unchanged.

The eight-test process had outer 150 seconds, inner 120 seconds and per-test 20 seconds. It completed in the CLI-reported 7.546 seconds: **8 tests, 7 passed, 1 failed; 503 assertions; 0 errors, timeouts, skips, pending, risky tests, non-test failures or orphan nodes**. The complete raw engine output and CLI JSON are retained. This is a failed baseline, not overall acceptance.

| Original case | Result |
|---|---|
| Nonzero witch→eye→witch pool reuse | passed |
| Active effects pause/stop/restart | passed |
| Real application pause/menu/new run | passed |
| Full pool, no eviction or late retry | passed |
| Boundary placement characterization | passed |
| Real obstacle placement | passed |
| Injected second-placement failure characterization | passed |
| Summoned worm seeks/moves/erodes | **failed** |

The worm case fails only at line 257: after 600 manually stepped 1/60-second ticks, `field.is_flower(flower)` remains true. Its preceding assertions establish that a worm existed, the flower existed, the selected destination equalled that flower, and distance decreased. They do not establish arrival, clear target geometry, an actual erosion call, or fully equivalent physics-server advancement. The test logs do not include its final coordinates, collision state or behavior clock. Classify this as a real failed test expectation with **undetermined cause**, not a demonstrated absence of worm erosion in normal play. Do not silently change the old assertion or increase its tick limit. A separate instrumented diagnostic would need positions, clearance, wall normal, behavior timer and erosion-call evidence before attributing it to the fixture or implementation.

The boundary case records clipped actual positions (e.g. x=990 for a ring centered at x=900), while the frozen warning draws the original radius-310 points. The injected placement-failure case confirms retention of random first-spawn positions when the subsequent ring placement rejects them. These characterization passes substantiate the known warning/placement risk; they do not validate the behavior as acceptable. The separate approved repair candidate must change these expectations in a new suite, preserving this baseline.

All Godot processes were confirmed absent and the exclusive engine window was explicitly released immediately after tests. No further engine was started during archiving or offline repair preparation. Visual correctness, every Boss phase/skill, and natural crystal progression are outside this evidence.
