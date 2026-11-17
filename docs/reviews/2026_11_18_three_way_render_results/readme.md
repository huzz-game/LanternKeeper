# Three-way rendering results on the same current source

2026-11-18, Asia/Shanghai. **Nine scheduled runs completed successfully; no candidate was merged.** The coordinator-exclusive window was released immediately after the ninth run. No extra normal-scene runs were added, no failed performance runs were discarded or retried, and all original logs/raw samples are retained.

Sources are frozen at7b86c137652904895803f31a74ef1be00d916472. Preparation, exact code/scene differences,98/98 root tests for each source, ten-cycle lifecycle checks and ten full-frame zero-RGBA-difference comparisons are preserved in commit faee619 at ../2026_11_18_three_way_render_prepare. All three source manifests were checked before sampling and after every run and remained unchanged. AI, saves, collision, pool indices, fonts and current interface behavior are identical except for the explicitly recorded rendering changes.

## Measurement conditions

Variants: baseline=independent materials/original shadows; shared=shared material/original shadows; batched=shared material plus the corrected same-factor near-Y batch component. Each gets three runs with the identical stress180 fixture, seed1117,10 seconds warmup and20 seconds sampling. Run order rotates B/S/T → S/T/B → T/B/S, so each variant occupies each ordinal position once.

Actual Compatibility/ANGLE rendering at1280x720, default configuration, Dummy audio, VSync disabled and uncapped. No headless/fixed-FPS performance samples. These are standalone editor-executable measurements, not exported release or mobile results. Raw reports preserve engine/build/features, viewport, hardware and isolated user-data paths. GPU timing is unavailable and is not interpreted as zero GPU cost.

Local engine: 4.7.2-stable (official); GPU: ANGLE (Intel, Intel(R) UHD Graphics 630 (0x00009BC8) Direct3D11 vs_5_0 ps_5_0, D3D11-27.20.100.9664) (Google Inc. (Intel)); CPU: Intel(R) Core(TM) i5-10500 CPU @ 3.10GHz; renderer/driver: gl_compatibility/opengl3_angle.

## Every run

| Order | Round | Variant | Frames | Mean frame ms | P95 ms | P99 ms | Mean draw calls | Render CPU mean ms | Fallback / observed frames |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 1 | baseline | 985 | 20.3119 | 33.314 | 44.805 | 444.654 | 8.710 | — |
| 2 | 1 | shared | 1045 | 19.1458 | 33.220 | 45.967 | 334.422 | 7.949 | — |
| 3 | 1 | batched | 1053 | 18.9965 | 32.682 | 44.473 | 159.236 | 6.164 | 0/1042 |
| 4 | 2 | shared | 1052 | 19.0284 | 32.675 | 43.588 | 331.412 | 7.931 | — |
| 5 | 2 | batched | 1066 | 18.7645 | 31.066 | 42.067 | 161.519 | 6.088 | 1/1050 |
| 6 | 2 | baseline | 943 | 21.2129 | 35.457 | 46.833 | 444.276 | 8.987 | — |
| 7 | 3 | batched | 1083 | 18.4720 | 31.223 | 41.754 | 159.560 | 6.011 | 1/1070 |
| 8 | 3 | baseline | 993 | 20.1534 | 34.125 | 42.363 | 446.930 | 8.576 | — |
| 9 | 3 | shared | 1130 | 17.7101 | 31.019 | 41.337 | 331.987 | 7.482 | — |

## Three-run summaries

Arithmetic mean of each variant's three run summaries:

| Variant | Mean frame ms | Mean per-run P95 ms | Mean draw calls | Mean render CPU ms | Mean-frame reduction vs baseline |
| --- | ---: | ---: | ---: | ---: | ---: |
| baseline |20.5594|34.2987|445.286|8.7577|—|
| shared |18.6281|32.3047|332.607|7.7874|9.39%|
| batched |18.7443|31.6570|160.105|6.0878|8.83%|

The P95 column is the arithmetic mean of three per-run P95 values, not a pooled percentile. The batched mean is0.1162ms slower than shared in this sample set, while its mean per-run P95 is0.6477ms lower. Run-mean ranges overlap: shared17.7101–19.1458ms and batched18.4720–18.9965ms; run-mean sample standard deviations are0.7972 and0.2628ms respectively. With three runs per variant, these results do not establish a statistically decisive total-frame advantage between the two optimized versions. No run was excluded to make either variant win.

Compared with baseline, shared reduces draw calls25.30% and measured render CPU11.08%; batched reduces draw calls64.04% and render CPU30.49%. Lower render CPU/draw calls do not translate into a correspondingly lower total frame interval here. The remaining main-thread/script/physics/driver cost has not been isolated by this experiment.

**None meets60FPS under this pressure fixture:** both optimized means remain above16.67ms and P95 is around31–33ms. Earlier-version timings are not pooled into this comparison.

## Coverage, fallback and diagnostics

All nine runs have77 population observations. Each observation has180 active enemies,184 instantiated enemies and first pool-child index0. Baseline/shared preserve180 original visible shadows. Batched checks original-visible shadows plus batch instances equals180, including legal fallback states. All structural contract and coverage checks pass. Every strict engine diagnostic log is clean.

Per-process-frame counters are differenced between the first and last4Hz observation; these observed intervals explicitly exclude fractional edges of the20-second sampling window:

- Batched round1:0/1042 fallback frames.
- Batched round2:1/1050, reason near_anchor.
- Batched round3:1/1070, reason near_anchor.
- Total: **2/3162 =0.06325%**, all near Hero/Trail anchors. near_enemy, contract and pool counters remain zero.

Thus the same-factor rule removed the frequent enemy-enemy fallback seen in the previous conservative candidate without dropping shadows in the observed samples. The independent60-pair GPU proof remains in ../2026_11_18_same_color_shadow_proof. This low fallback rate is measured for the current workload, not a guarantee for every future effect or material.

## Recommendation for review, not a merge

Prefer reviewing the shared-material-only path first: its observed total-frame result is comparable, with the smaller five-file rendering change and no batch sorting/visibility-restoration contract. The batch candidate remains useful evidence of lower render submission cost, but this set does not show a clear total-frame advantage sufficient by itself to justify its extra component and ordering/lifecycle maintenance. Selection remains the coordinator's decision; no production rendering code was changed by this measurement task.

Both optimized paths retain the known instance-uniform capacity constraint: the tested production lifecycle reuses one184-node pool, while two simultaneous full pools previously exceeded the tested capacity. Mobile or different rendering backends need their own validation. The next optimization target should be selected from an actual CPU/physics profile rather than further visual reductions inferred from draw count alone.

## Evidence

reports_samples contains all nine raw per-frame series, population and reason snapshots, metadata, complete logs, screenshots, commands, summary and aggregate. The sampler source and three checked source manifests are included; code and original1199-file freeze provenance are in faee619. aggregate.json records the exact numerical summaries, run variation and fallback totals. Archive hashes and raw-byte attributes preserve the evidence.
