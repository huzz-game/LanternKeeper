# Enemy shared material: evidence and limits

Date: 2026-11-17 (Asia/Shanghai). This is an isolated candidate, **not merged into live gameplay**.

## Result

The minimum rendered test confirms per-instance `edge_light` and `flash_amount` work on this machine's Godot 4.7.2 Compatibility renderer using ANGLE. Three local/shared RGBA pairs have **zero differing pixels and zero maximum channel error**. The mixed-parameter positive control changes 23,278 pixels versus all-zero parameters. Four distinct local material IDs become one shared material ID. Parameter permutation also matches; this rules out a trivial all-instances-use-one-value result for the tested samples.

The following pressure comparison has **one run per variant**. It is screening evidence, not a stable performance conclusion or a 60 FPS pass.

| Metric | Original local materials | Shared enemy material |
| --- | ---: | ---: |
| Sampled frames | 956 | 1108 |
| Mean frame interval (ms) | 20.923841 | 18.055392 |
| P95 frame interval (ms) | 34.890 | 31.207 |
| Mean draw calls | 446.665272 | 331.885379 |
| P95 draw calls | 482 | 373 |
| Mean measured render CPU (ms) | 8.781341 | 7.608003 |
| P95 measured render CPU (ms) | 13.818000 | 12.618000 |

Both runs record 180 active enemies in all 77 population observations. CPU-estimated visible enemy ranges are 166–180 and 165–180 respectively. The driver follows the same game-state-based movement policy; these are real-time simulations, not identical per-frame replays. Their final simulation elapsed times differ slightly (29.1333 vs 29.0333 seconds), so final gameplay screenshots are evidence of rendering and scene content, **not pixel-equivalence pairs**. The separate fixed-state minimum test supplies the pixel comparison.

## Scope and conditions

- Original source copied from the QA frozen source used by `build/rendered_profile/20261117_230653_25368`. Baseline matched that report's frozen file manifest exactly before preparation.
- Candidate modifies only the shadow enemy material binding, four shader parameter call sites, and adds one enemy-only instance-uniform shader/material plus engine-generated shader UID. Hero shader and code are unchanged.
- Fragment formula unchanged. Parameter caching, conditional redraw, collision, shadow rendering, scenery, foliage, and Y sorting were not optimized in this comparison.
- Godot 4.7.2 official editor executable, Windows, Intel UHD Graphics 630, `gl_compatibility`, `opengl3_angle`, `Dummy` audio, 1280×720, VSync disabled, no max FPS cap, seed 1117.
- Each fresh process: 10 seconds warmup + 20 seconds measurement. Original QA pressure probe unchanged: 180 high-HP enemies, four rank-5 awakened arts, four rank-5 wicks, player invulnerability, suppressed ordinary spawn timer.
- Main-thread wall frame interval includes engine/scripts/physics/driver waiting; it is not isolated CPU execution time. GPU timing is unavailable, **not zero GPU cost**. These are not exported-release or mobile-device measurements.
- Coordinator confirmed all other engine sessions ended before the successful sample-only run. All sample logs are retained. Source manifests were checked before and after sampling with no drift.
- Both isolated variants passed lint and validate with zero errors and warnings. The candidate's node structure was inspected. No new full collision regression was run for this performance screening; collision code and resources are byte-identical between variants.

## Files and reproducibility

`minimal_rgba/` contains the small project, texture, shaders, scenes, runner, raw PNGs, material IDs, logs, and comparison JSON. `stress_ab/` contains complete frame/population records, PNGs, logs, exact source manifests, candidate patch, original scene operation, and runner scripts. Runtime paths in original records intentionally preserve the actual temporary paths used; archived runners are provenance, not relocated one-command launchers.

`candidate.patch` includes normal scene serialization removing redundant inherited overrides. Its mover instance still inherits the same mask, motion mode, disable mode and script from the unchanged component scene. It does not remove collision.

`archive_sha256.json` verifies the copied evidence bytes. The main repository's current files may have advanced independently; use recorded frozen manifests rather than current HEAD to reconstruct this comparison.

## Preserved failed preparation attempts

1. A 20-second candidate import cap expired before any warmup or sample. Preparation may have overlapped trailing QA headless work. `runs=[]`; no performance claim is made. The original timeout handler held import stdout in memory and did not preserve that partial log; this limitation is explicitly recorded.
2. The next baseline lint reported a missing `build/result_landscape/` screenshot output directory, since build outputs are excluded from frozen snapshots. The same empty output directory was created in both isolated variants, with no source changes. The warning and failed summary remain archived.
3. Final preparation used bounded 120-second imports, direct file logs, separate validation and sampling. Both imports made no source metadata changes.

## Next experiment

Prepare a separate candidate from the shared-material frozen source, hiding **only** each enemy's `Shadow` Polygon2D. This is an intentional visual ablation for attribution and **must not be merged as a production optimization**. Keep Sprite2D, AI, physics, movement and Y sorting untouched. If savings are meaningful, investigate batching that preserves every translucent overlap and the absolute ground `z_index = -1`; do not assume a single merged opaque silhouette is equivalent.
