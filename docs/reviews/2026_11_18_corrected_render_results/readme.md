# Corrected rendering candidate: second exclusive A/B window

2026-11-18, Asia/Shanghai. Six scheduled runs completed successfully, no discarded/retried performance runs, and the coordinator-exclusive engine window was released immediately. No extra normal-scene measurements were added and no rendering candidate was merged into live gameplay.

These samples measure the **corrected near-equal-Y fallback/lifecycle implementation**, frozen from ff72e8f. They do not reuse the earlier imperfect candidate's timings. Exact source, original commit/fingerprints, scene diffs, 97/97 root tests per side and six main-scene pixel comparisons are preserved in commit 3249101 at ../2026_11_18_corrected_render_candidate. The manifests copied here match that source. The sampler checks them before and after each run.

Baseline has independent enemy materials and original shadows. Candidate has shared material plus batches and conservative near-Y fallback. AI301fa38, RNG51aeefe, profile-v3 e585586, gamepad-A d853ea2, collision and pool indices remain identical. The two sides have identical measurement helpers. No capacity setting, enemy count or original shadow geometry was reduced.

## Results

Same stress180 fixture, seed1117, default Compatibility/ANGLE, 1280x720, Dummy audio, editor executable. Baseline/candidate alternate three times, 10 seconds warmup and 20 seconds sampling each. VSync disabled, uncapped, real rendered wall-frame measurements. GPU timing is unavailable, not zero GPU cost.

| Repeat | Source | Frames | Mean frame ms | P95 ms | Mean draw calls | Render CPU mean ms | Fallback frames / observed frames |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | baseline | 1002 | 19.9750 | 33.223 | 446.753 | 8.541 | — |
| 1 | candidate | 1056 | 18.9517 | 31.640 | 245.719 | 6.835 | 517/1045 (49.47%) |
| 2 | baseline | 997 | 20.0632 | 33.670 | 446.634 | 8.433 | — |
| 2 | candidate | 1048 | 19.0889 | 32.215 | 241.419 | 6.741 | 470/1039 (45.24%) |
| 3 | baseline | 973 | 20.5615 | 34.317 | 446.787 | 8.600 | — |
| 3 | candidate | 1037 | 19.2890 | 32.151 | 263.574 | 6.961 | 623/1026 (60.72%) |

Arithmetic means of the three run summaries:

- Mean frame interval: **20.1999 → 19.1099 ms**, improvement **5.40%**.
- Mean of per-run P95: **33.7367 → 32.0020 ms**, improvement **5.14%**; this is not a pooled percentile.
- Mean draw calls: **446.725 → 250.237**, reduction **43.98%**.
- Mean render CPU: **8.5244 → 6.8454 ms**, reduction **19.70%**.

The candidate remains above 16.67 ms mean, and its P95 is roughly 32 ms. **60 FPS has not been achieved.** These are editor-executable Windows measurements, not release-export or mobile measurements. The data does not isolate remaining script/physics CPU cost.

## Shadow coverage and fallback

Each run has 77 population samples. Every sample retains 180 active enemies, 184 instantiated enemy nodes and first child index0. Baseline always records 180 original visible shadows. Candidate checks original-visible shadows plus batch instances equals180: normal states are 180 batched/0 original; legal fallback states are 0 batched/180 original. Every structural contract and shadow coverage check passes. All six strict engine logs are clean.

The component increments counters each actual _process frame. Those cumulative counters and independent reason dictionaries are observed at4Hz. Counts below are deltas from first to last observation, explicitly excluding fractional sample-window edges:

- Candidate1: 517/1045 fallback frames, 49.47%, all near_enemy; interval0.019920–19.847845s.
- Candidate2: 470/1039, 45.24%, 469 near_enemy and1 near_anchor; interval0.020843–19.875774s.
- Candidate3: 623/1026, 60.72%, all near_enemy; interval0.018117–19.833445s.
- Total observed: **1610/3110 = 51.77%**. Contract and pool fallbacks are zero throughout.

Thus near-equal enemy-Y fallback is common in the measured workload and materially limits batch usage. There is still a measured net improvement, but these results do not establish that the more complex batch path is preferable to shared material alone. That alternative has not been tested against this same current baseline in a three-run window.

## Evidence and next decision

reports_samples contains every full raw frame series, 4Hz population/counter records, feature flags, viewport and hardware metadata, diagnostic log, screenshot, command, summary and aggregate. sample_only.py includes coverage/contract checks. The pressure fixture changes and measurement limitations are disclosed in each raw report.

The coordinator suggested a separate GPU pixel experiment for same-effective-RGBA enemy shadows, keeping Hero/Trail fallback conservative. Any change based on that experiment needs actual pixel evidence and a new candidate measurement; it must not be assigned the timings here. No such follow-up is part of this six-run result. Shared-material-only comparison and a measured CPU/physics breakdown remain separate future decisions.
