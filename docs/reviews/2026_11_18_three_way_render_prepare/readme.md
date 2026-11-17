# Current-production three-way rendering comparison: prepared

2026-11-18, Asia/Shanghai. **Correctness preparation complete; no performance samples and no live merge.**

All three sources are frozen from committed Git blobs at **7b86c137652904895803f31a74ef1be00d916472**, with1199 original source files. Required ancestors include AI301fa38, RNG51aeefe, gamepad-A d853ea2, profile-v3 e585586, typography/plaque1eff668, and current focus/upgrade-HUD7b86c13. No uncommitted worktree changes or old gameplay scripts were copied over the new source.

| Label | Implementation | Differences from production baseline |
| --- | --- | --- |
| baseline | Independent enemy ShaderMaterials, original Polygon2D shadows | None except common diagnostic/profiling helpers |
| shared | Shared instance-parameter material, original Polygon2D shadows |5 files: shader/material/UID, scene binding, four rendering-parameter calls |
| batched | Shared material plus corrected shadow batches |12 files, adding batch resources/UIDs and NightWorld sibling binding |

The batch version contains the60-pair-tested same-factor near-Y rule from ../2026_11_18_same_color_shadow_proof. Identical shadow color/modulation factors permit enemy-enemy near-Y batching; differing factors restore original polygons. Hero/Trail near-Y boundaries still restore originals. Cleanup for disable/hide/detach/free remains intact. This is a new variant, not the more conservative candidate measured in the earlier second window.

## Correctness gates

- **98/98 root tests on each of the three sources**, no failed/error/skipped tests.
- All three import, lint, validate, profiler parse, and world/enemy scene-inspection checks pass. Lint and validation have zero errors and warnings. Imports changed no source metadata.
- Both optimized enemy scripts are byte-identical to each other. Reversing their four rendering-parameter-call replacements recovers baseline bytes exactly. The allowed-difference manifest check rejects any unrelated AI, save, collision, pool, UI, font or gameplay changes. Shared-only NightWorld remains identical to baseline.
- The component is explicitly typed and its maximum line width is97 columns with four-column tab expansion.
- Each source executes ten actual start_run / _show_menu cycles. Each retains one world ID and the same184 resident pool IDs across all20 state records; active counts alternate180 and0. Batch instances total180 in active batched states and0 in menu states.
- First and tenth runs generate12 raw full-world images. Ten comparisons pass with **zero different pixels in every RGBA channel**: within-source control/mode comparisons plus production-baseline versus each optimized source. All images are1280x720. No masks, resizing or tolerance.
- Visual captures use the local Compatibility/ANGLE GPU, Dummy audio and fixed60FPS solely for raster proof, not performance. All three full engine logs pass the strict diagnostic policy.
- After visual execution, all three source trees still match their prepared frozen manifests. readiness.json records the lifecycle/image-size/source-integrity audit and confirms no reports_samples directory exists.

## Prepared performance schedule, not yet run

sample_only.py is ready for the coordinator's next exclusive window. It checks preparation, visual proof and frozen manifests before sampling, and checks manifests again after each run. It refuses to overwrite existing samples. It uses stress180, seed1117, ten seconds warmup and twenty seconds sampling, default Compatibility/ANGLE,1280x720, Dummy audio, no VSync or FPS cap.

The planned nine runs balance each variant's ordinal position:

1. baseline, shared, batched
2. shared, batched, baseline
3. batched, baseline, shared

Each variant occupies each position once and is measured three times. No normal-scene runs are appended. Every raw report includes wall-frame/renderCPU/draw-call series, actual renderer/build/hardware/features/viewport metadata, probe overhead and visible-enemy estimates. GPU timing availability is reported honestly.

All variants must maintain180 active enemies,184 instantiated pool nodes and first child index0. Baseline/shared require180 original visible shadows and no batch node. Batched requires original-visible shadows plus batch instances equals180: normal mode180/0 and legal fallback0/180. Contract/pool-state failures abort the sample. Per-process-frame cumulative batched/fallback counters and reason snapshots are recorded at4Hz; sampler deltas explicitly describe the observed first-to-last4Hz interval and exclude fractional edges.

This preparation does not establish which variant is faster or preferable to maintain. Earlier timings belong to their exact earlier candidate versions and cannot answer this three-way comparison. Selection and any production merge remain pending the new measurements.

## Evidence and reproduction

freeze_sources.py records the raw-blob freeze and required ancestor checks. freeze.json fingerprints all original files. reports_prepare has every import/lint/validate/test/parse/inspect log, exact variant patches, successful summary and frozen manifests. reports_visual has three strict engine logs, per-cycle object IDs, raw images, commands and comparisons. sources contains all differing files and common helpers; unchanged inputs are recoverable from the recorded commit. common_probe.patch documents the identical telemetry applied to all variants.

No current game assets or code were changed by this task. Existing capacity/API constraints remain: one184-object production world is supported by the tested lifecycle; two full simultaneous pools previously exceeded instance-uniform capacity. Component shutdown must restore original visibility rather than merely stopping its process callback. New canvas ordering/material/lighting conditions require renewed contract and pixel verification.
