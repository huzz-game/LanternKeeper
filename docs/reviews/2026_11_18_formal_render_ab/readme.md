# Same-version rendering A/B: three alternating pressure runs

2026-11-18, Asia/Shanghai. **Historical candidate measurements, not a production merge or 60 FPS pass.** Later near-equal-Y diagnostics found ordering differences in this exact candidate; see ../2026_11_18_shadow_batch_boundaries. Keep these performance samples attached to the measured bytes. The later fallback/lifecycle fix is not included in these timings.

Both sources were frozen from committed Git objects at f3b83ee568df7e30b5b9ad25d6a2671709f067b5, with verified ancestry containing AI fix 301fa38 and SeededRng fix 51aeefe. Uncommitted working-tree changes were not copied. freeze.json records all 1181 original file hashes. Secret credentials and source-art/review/build caches are excluded.

Baseline retains individual enemy ShaderMaterials and original Polygon2D shadows. Candidate adds shared instance-parameter material and three ordered shadow batches as a sibling before EnemyPool. Four render-parameter calls are the only ShadowEnemy script edits: the preparation assertion reverses those four replacements and requires byte equality to baseline. Pool child indices, AI, collision, seeded RNG and production lifecycle are otherwise identical. Both sides receive the identical common_probe.patch for runtime metadata; its overhead is included in the measured wall-frame intervals.

## Results

Each run uses the same constructed pressure fixture: seed 1117, 180 active ordinary enemies, 184 resident pooled enemy nodes, four rank-5 awakened arts, four rank-5 wicks, invulnerable player, suppressed ordinary spawn timer. Runs alternate baseline/candidate three times. Each has 10 seconds warmup and 20 seconds measured time, VSync disabled and no FPS cap. No headless/fixed-FPS performance samples. Coordinator provided an exclusive engine window and it was released immediately after all six runs.

| Repeat | Source | Frames | Mean frame ms | P95 ms | P99 ms | Mean draw calls | Mean render CPU ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | baseline | 1011 | 19.7909 | 33.601 | 40.685 | 444.515 | 8.422 |
| 1 | candidate | 1113 | 17.9746 | 31.491 | 41.190 | 158.374 | 5.904 |
| 2 | baseline | 1003 | 19.9495 | 33.769 | 44.771 | 444.567 | 8.455 |
| 2 | candidate | 1123 | 17.8117 | 30.160 | 40.848 | 159.017 | 5.863 |
| 3 | baseline | 994 | 20.1284 | 33.423 | 43.116 | 446.572 | 8.544 |
| 3 | candidate | 1100 | 18.1859 | 30.594 | 40.406 | 163.862 | 5.991 |

Arithmetic means of the three run summaries:

- Frame mean: 19.9562 to 17.9907 ms, reduction 9.85%.
- Per-run P95 mean: 33.5977 to 30.7483 ms, reduction 8.48%. This is the mean of three P95 values, not a pooled percentile.
- Draw calls: 445.218 to 160.418, reduction 63.97%.
- Render CPU: 8.4739 to 5.9194 ms, reduction 30.14%.

Every run has 77 population observations. All record 180 active enemies, 184 instantiated pool nodes and first pool-child index 0. Every candidate observation reports batching enabled, empty contract reason and exactly 180 shadow instances. All strict runtime logs pass without diagnostic exemptions. Per-frame measurements, probe overhead, visible-enemy estimates and final screenshots are retained. No failed performance run was discarded or retried: six were scheduled and six completed.

The candidate still exceeds 16.67 ms mean and has P95 around 30–31 ms. It has not met 60 FPS. Render CPU improvement exceeds total-frame improvement; no GPU timings are available, so GPU cost is unknown, not zero. This result does not identify the remaining CPU/physics cost, which requires separate measurement.

## Runtime and scope

Engine: 4.7.2-stable (official). GPU: ANGLE (Intel, Intel(R) UHD Graphics 630 (0x00009BC8) Direct3D11 vs_5_0 ps_5_0, D3D11-27.20.100.9664) (Google Inc. (Intel)). CPU: Intel(R) Core(TM) i5-10500 CPU @ 3.10GHz. Renderer: gl_compatibility; driver: opengl3_angle; audio: Dummy.

1280x720, same default ANGLE configuration; capacity settings were not increased. These are standalone editor-executable runs, not exported release builds or mobile-device measurements. Every raw report includes actual feature flags, viewport HDR/MSAA/alpha settings, display server, hardware, engine revision, isolated user-data path and the full sample conditions.

The main-thread frame interval is wall time between process_frame callbacks, including engine/scripts/physics and render/driver waiting. Render CPU is the measured viewport render time. Rolling one-second process/physics maxima are retained only as context and are not interpreted as per-frame CPU breakdowns. The 4 Hz visible-enemy count is a sprite-rectangle estimate, not a GPU occlusion query.

## Files and gates

reports_prepare contains import/lint/validate/inspect logs, precise allowed differences, candidate.patch and final file manifests. Import changed only three new candidate UID files; baseline import changed no source metadata. Both lints and validations have zero errors and warnings. The candidate patch includes dispatcher normalization of inherited scene properties; no pool children were added and the runtime checks retain original actor indices.

sources contains exact changed candidate files, their baseline equivalents, the common profiler and seeded RNG script. freeze.json plus the recorded Git commit reconstruct the full baseline; all relevant runtime assets remain unchanged. prepare_only.py and sample_only.py are separate, and the sampler checks frozen manifests before/after measurements and refuses to overwrite prior samples. Original absolute command paths are preserved.

No measured rendering code was merged into live gameplay. Subsequent independent diagnostic revisions are not represented by these performance numbers. Normal-new-game candidate runs were not performed in this window.
