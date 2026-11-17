# CPU segmentation results — 2026-11-18

The new nine-run batch passed all gates. The principal measured script-update cost is the enemy-update subtree. BloomField drawing and NightWorld drawing are also material costs. No production code, enemy count, effect, collision frequency, or candidate optimization was changed. The exclusive window was released immediately after completion; no natural ten-depth chain was started.

The frozen production commit is `4ae891ee2e76a0320d8e5b3a92f6f7a2839758c7`. Only the complete `window_20261118_024140` batch is accepted. Three earlier failed attempts are preserved separately and are not pooled with these results.

## Frame intervals and observation perturbation

Each group has three fresh processes, ordered B/C/T → C/T/B → T/B/C. Every run uses seed 1117, the existing 180-enemy stress fixture, 10 real seconds warmup and 20 real seconds sampling, with an unchanged 60-second external process limit.

| Group | Mean frame ms | Range of run means | Mean of per-run P95 ms | Mean of per-run P99 ms |
|---|---:|---:|---:|---:|
| B: original runtime + common observer | 17.9844 | 17.8016–18.1533 | 31.3737 | 39.5727 |
| C: count-only instrumentation | 19.2931 | 18.8772–19.7446 | 32.8900 | 43.2973 |
| T: timed instrumentation | 19.3420 | 19.2756–19.4079 | 33.4283 | 43.4177 |

Relative to B, the observed mean interval increases 7.28% for C and 7.55% for T. These are observed perturbations of an interactive rendered workload, not precise removable overhead constants. C/T mean ranges overlap; the 0.049 ms difference between their group means does not establish a precise timer-only cost. The common per-frame observer/input work averages 0.112/0.119/0.116 ms in B/C/T and is retained in every group's frame measurements.

The synthetic 20,000-iteration microbenchmark (nine balanced repeats per mode) averages 0.0449 microseconds per empty-loop iteration, 0.4738 for count-only probe calls, and 0.6029 for timed probe calls. It includes loop/branch overhead, does not reproduce all wrapper and nesting costs, and is not subtracted from gameplay results.

The baseline mean and P95 remain above a 16.67 ms frame budget under this fixture. This is not an exported-release or mobile certification. Earlier 18.63 ms shared-material measurements are from a different frozen experiment and are not pooled or treated as a new optimization delta.

## Principal measured segments

All values below are arithmetic means of the three T runs. These are **inclusive elapsed wall durations**, including nested calls, instrumentation and any scheduling interruption. They are not isolated CPU busy time. Ancestor and descendant rows overlap; do not sum them. Exclusive/self time was not measured.

| Segment | Inclusive ms per physics step | Inclusive ms per observed render-frame interval | Scope |
|---|---:|---:|---|
| NightWorld._physics_process | 4.9379 | 5.7368 | Script callback, not the entire native physics step |
| NightWorld._tick_enemies | 3.9602 | 4.6010 | Within the world callback; approximately 80.2% of its measured duration |
| ShadowEnemy.tick | 2.9616 | 3.4408 | Aggregated enemy instances; nested inside enemy update |
| WorldMover.resolve_motion | 1.2189 | 1.4161 | All instrumented movers, including hero and enemies |
| Native move_and_collide call span | 0.6273 | 0.7288 | Nested within resolve_motion; not all physics-engine work |
| BloomField._draw | — | 1.5883 | Aggregated across instances executing the instrumented base method |
| NightWorld._draw | — | 1.0323 | Script drawing work |
| NightWorld._tick_shots | 0.2546 | 0.2958 | Includes targeting, movement and collision handling |
| Shot/enemy collision loop | 0.1364 | 0.1584 | Nested within shot update |
| BloomField.tick | 0.1122 | 0.1304 | Flower-state update |
| Mask texture update span | 0.0043 | 0.0049 | Nested texture submission call, not GPU execution |

The evidence supports prioritizing further investigation of enemy update/movement and script drawing over assuming the shot collision loop or bloom-mask upload is the dominant cost in this fixture. It does not yet isolate which operations within Enemy.tick account for its remaining time, and no operation has been optimized here. Global per-method counters aggregate matching instances; BloomField is also instantiated for UI map views in this application. The current profile cannot assign its aggregate _draw cost to individual scene paths or prove a hidden-view bug.

The measured render-CPU monitor averages 7.572/7.609/7.479 ms in B/C/T. Its scope and sampling boundary differ from the script counters and full-frame interval; subtracting it from another measurement would not yield a valid missing-CPU budget. Native physics counters and rolling process/physics maxima are contextual only. Collision-pair counters do not account for every explicit kinematic query. GPU timing is unavailable in all nine runs, not zero-cost GPU execution.

## Fairness, validation and coverage

- Hardware/backend: Intel Core i5-10500, Intel UHD Graphics 630 via ANGLE D3D11; Godot 4.7.2 editor executable, Compatibility, 1280×720, Dummy audio, VSync off, uncapped. No headless or fixed-FPS performance measurements.
- The baseline's 1249 included committed files matched their Git-derived SHA-256 manifest. Instrumented body reconstruction reproduced the original six scripts, and C/T source bytes were identical. No autoload or scene node was added by the probe.
- Three import passes and nine driver parser checks passed. A headless fixed-step behavioral check then compared complete recorded state and all 180 active enemy indices at initialization and steps 120/360/600 across B/C/T. This is equivalence evidence, not performance evidence.
- All nine rendered runs passed strict diagnostics, result/schema/renderer checks, source-manifest checks before and after each run, and full pool invariants. There are 695 population observations: each retains 180 active enemies, 184 resident nodes, first pool-child index 0, first active index 183, and the entire initial active sequence 183 through 4. All nine real 1280×720 screenshots are preserved.
- Each sample contains 1201 or 1202 global physics steps. Real-time frame/input scheduling produces slightly different trajectories and draw-call averages (334.34/330.19/326.71), despite fixed seed and the identical input policy. Fixed-step equivalence does not make the nine rendered traces frame-identical. Three repetitions give limited precision; no significance claim or sample exclusion is made.
- Observed callbacks are inclusive and not exhaustively instrumented. Native physics-engine stepping, driver waits, UI work and other script paths are not independently isolated. No exclusive timing is inferred from overlapping totals.

## Preserved failures and corrected contract

1. `window_20261118_022932`: parser rejected assignment through a constant Script reference. Observation shutdown was changed to a static `stop()` method.
2. `window_20261118_023233`: offline repair introduced CRCRLF bytes. Generated/modified analysis scripts now use explicit UTF-8 byte writes, with strict no-CR/no-BOM and external-assignment checks.
3. `window_20261118_023506`: all preflight checks passed, but the first rendered baseline failed a field-semantic assertion. Historical `first_enemy_index` meant `_world._enemy_pool.get_child(0).get_index()`; the new driver mistakenly recorded `_world.enemies[0].get_index()`. The first means 0, while the latter correctly means 183 for this frozen LIFO pool. This was an observation error, not a production pool defect. The old meaning was restored, a separately named first-active field was added, and full sequence invariants were introduced. No production order was changed.

All failed attempts retain original logs, reports and available source bytes. The final batch started from full preflight and reran all nine measurements; no earlier sample was promoted or reused. `pool_contract_correction.json` records the definition and frozen-source derivation.

## Natural ten-depth chain: feasibility only

The existing progression driver supports a fresh earned-mode save and continuation on the same frozen ledger in batches of one or two attempts. It verifies natural settlement, the exact saved profile, and an independent-process restart/menu readback. It does not accept `--runs 10`; a coordinator can sequence bounded batches until depth-10 victory. A technical failure blocks continuation. A natural defeat is technically valid and can cause another attempt at the same depth, so a strict one-attempt-per-depth chain needs an external stop-on-defeat decision.

Retain the public radius-105 movement/enemy-avoidance/upgrade/skill policy and 150-second gameplay-process limit, 140-second internal guard, and 45-second readback cap. Earlier earned-depth 1/2 records took 138.633/140.517 seconds including restart; ten first-attempt victories would suggest about 23–25 minutes plus setup. A conservative ten-attempt process-cap budget is 32.5 minutes plus initial import/checks. Failure may prevent reaching depth 10; do not extend limits or pre-unlock progression.

Use one explicitly identified, uninstrumented production commit with a preserved source/tool manifest, a genuinely new profile, and the same snapshot/ledger for every batch. Do not resume the old two-depth save or any fixture save. The unchanged earned driver purchases Hua Ling only after sufficient naturally earned shards, while continuing to play Ah Ying; disclose this behavior if reused. No ten-depth chain was started, and none will start while other engine work is active.
