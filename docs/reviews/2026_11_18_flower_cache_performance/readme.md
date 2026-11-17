# Flower metadata cache: uninstrumented six-run A/B — 2026-11-18

The candidate is supported for integration review: all three adjacent comparisons favor it, the group mean frame interval falls 5.09%, and the prior 12 controlled visual states are pixel-identical. This is a modest measured improvement, not a stable-60-FPS or commercial acceptance result. This measurement task changed no production code and started no natural ten-depth chain. After reviewing the results, the coordinator integrated the cache in `2a62b4a`; its production script SHA-256 matches the measured candidate.

All six scheduled runs completed successfully in the new `samples_20261118_030511` batch. No run was discarded, replaced, retried or imported from previous experiments. The exclusive window was released immediately afterward, before offline analysis and archival.

## Source and measurement conditions

The upstream snapshot identifies production commit `4b4715dd62eef779a2d4a12089dd3da1168974e8`. Both validated source manifests were checked before adding observation tools. Their only runtime difference is `game/bloom/bloom_field.gd`; the exact patch and both script versions are archived.

The candidate computes fixed per-cell flower hash, jitter, frame selection and size factor during reset and retains them in packed arrays. The size factor uses PackedFloat64Array. Dynamic growth, lighting, center, sway, draw order and input policy are preserved. The cache trades additional persistent array storage/reset work for less repeated draw-time computation. This experiment did not independently measure allocation footprint or reset latency.

Actual rendered Compatibility/ANGLE at 1280×720, VSync disabled, no frame cap, Dummy audio, seed 1117, existing stress-180 fixture. Every process warms up for 10 real seconds and samples for 20 real seconds, with the unchanged 60-second process limit. Order: **B/C → C/B → B/C**. This is the explicitly requested paired order, not an assertion that ordinal positions are perfectly balanced.

Hardware: Intel Core i5-10500, Intel UHD Graphics 630 through ANGLE D3D11. Engine: Godot 4.7.2 official editor executable in standalone runtime. These are not exported release, mobile, natural-play, headless or fixed-FPS performance measurements. GPU timing is unavailable in every run; zero-only measurements are not interpreted as zero GPU cost.

## Every run

| Order | Variant | Mean frame ms | P95 ms | P99 ms | Mean draw calls | Render CPU mean ms | Common observer/input mean ms |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | Baseline | 18.2275 | 31.850 | 40.494 | 334.614 | 7.6803 | 0.10772 |
| 2 | Candidate | 17.6837 | 31.225 | 39.350 | 327.213 | 7.5909 | 0.10429 |
| 3 | Candidate | 18.1339 | 31.832 | 38.980 | 335.141 | 7.7973 | 0.10676 |
| 4 | Baseline | 19.2179 | 33.786 | 46.085 | 336.043 | 7.9135 | 0.11396 |
| 5 | Baseline | 18.7875 | 32.745 | 38.713 | 334.423 | 7.8951 | 0.10924 |
| 6 | Candidate | 17.5518 | 30.364 | 40.112 | 328.799 | 7.5743 | 0.10386 |

## Three-run group summaries

| Metric | Baseline | Candidate | Reduction in group mean |
|---|---:|---:|---:|
| Mean frame interval | 18.7443 ms | 17.7898 ms | 5.09% (0.9545 ms) |
| Range of run means | 18.2275–19.2179 ms | 17.5518–18.1339 ms | — |
| Run-mean sample standard deviation | 0.4966 ms | 0.3052 ms | — |
| Mean of per-run P95 | 32.7937 ms | 31.1403 ms | 5.04% |
| Range of per-run P95 | 31.850–33.786 ms | 30.364–31.832 ms | — |
| Mean of per-run P99 | 41.7640 ms | 39.4807 ms | 5.47% |
| Mean draw calls | 335.027 | 330.384 | 1.39% |
| Mean render CPU monitor | 7.8297 ms | 7.6542 ms | 2.24% |
| Mean common observer/input work | 0.11031 ms | 0.10497 ms | Retained, never subtracted |

P95/P99 summaries above average the three independently computed nearest-rank percentiles, rather than pooling frames. Raw frame means and percentile calculations were recomputed from every raw series and matched the sampler reports.

Adjacent pair mean-frame reductions were 2.98%, 5.64% and 6.58%; the corresponding P95 differences were −0.625, −1.954 and −2.381 ms. The candidate has lower means and P95s in all three pairs, but P99 is not lower in the final pair. Three repetitions are insufficient for a strong statistical-significance claim. The baseline's middle run was slower; it remains included without adjustment.

The candidate's mean 17.7898 ms and P95 approximately 31.14 ms still exceed a 16.67 ms frame budget. The result supports reviewing this specific cache, not claiming that overall performance is solved. Real-time input/frame scheduling remains dynamic; the slight draw-call difference is not proof of fewer drawn objects or reduced visual fidelity. Controlled-state visual equality is separate evidence. The render-CPU monitor cannot be subtracted from frame time to isolate script self time.

## Observer, preflight and invariants

The common driver is the original `profile_rendered_night.gd` with only an initial active-index snapshot and 4Hz pool-contract fields added. Setup, movement/skill policy and input-release functions were checked byte-equivalent after newline normalization. Both variants use identical UTF-8/LF observer bytes. No CPU function/block timing, wrapper methods, counters, or cumulative timing-array snapshots from the earlier CPU investigation were used.

The observer cost includes the original frame/performance-monitor reads, population sampling and input work. The additions copy 180 indices at 4Hz in both groups. Its measured mean is about 0.105–0.110 ms per observed frame, including the original sampler work. There is no observer-free control in this experiment, so it is not a precise isolated incremental overhead measurement; no cost is subtracted.

Both observer scripts parsed in both variants. A separate headless fixed-60 preflight then ran 120 physics steps and checked initialization plus steps 30/60/90/120. Both variants retained 180 active enemies, 184 resident pool nodes, first pool-child index 0, first active-enemy pool index 183, and the full active sequence 183 through 4. The complete preflight records were equal. This preflight is contract validation only, not performance evidence.

All six strict runtime diagnostic checks, actual-render result validation, metadata/driver checks and screenshot requirements passed. Across **463** 4Hz observations, the full population/index invariants remained true. Source manifests were checked before and after every sample and around parser/preflight execution. There was no runtime-source change or pool-order manipulation.

## Prior candidate validation

Before this experiment, the coordinator's candidate validation reported 103 root tests, project validation with zero errors/warnings, a 300-frame main-scene run, and six controlled capture states at each of 1280×720 and 1920×1080. The 12 baseline/candidate image pairs cover grass/cave, reset/grid-size changes, lighting, clocks, position, size and stride changes. Those engine checks were not rerun during performance sampling. Their original logs/results are retained in the coordinator-owned [preparation archive](../2026_11_18_flower_cache_preparation) in commit `2a62b4a`, and all 24 PNG file hashes were independently checked against the equality report: each pair's PNG SHA-256 is identical and its reported RGBA changed-pixel count is zero. This performance archive includes copies of the upstream summary/equality report and source manifests, while the coordinator owns the full preparation/capture archive.

The upstream capture's initial shutdown failure is preserved with its original evidence rather than omitted. It was not a failed performance sample. The six-run batch itself had no failed or retried measurement.

## Recommendation and next work

Accept this candidate for the coordinator's integration decision on the combined basis of the narrow runtime diff, controlled full-image equivalence and consistent paired frame improvement. Retain the result's limits: small local sample, editor executable, artificial pressure state, unavailable GPU timing, unmeasured reset/allocation tradeoff, and no stable-60-FPS claim. Do not combine these six runs with earlier CPU-instrumented samples.

No gameplay/collision/AI changes or visual reductions are proposed by this report. The separate natural earned ten-depth scheduling task remains paused until explicitly assigned an engine window after visual validation; its 150/140/45-second boundaries are unchanged.
