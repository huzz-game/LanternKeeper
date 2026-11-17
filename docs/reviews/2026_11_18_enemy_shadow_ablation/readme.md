# Enemy shadow ablation — screening evidence

Date: 2026-11-18 (Asia/Shanghai). **Intentional visual change; not for production merge.**

The control is the frozen shared-enemy-material candidate from `../2026_11_17_enemy_shared_material/`. The candidate differs by exactly one scene property: `Shadow.visible = false`. It retains the enemy Sprite2D, parent visibility, animation, AI, collisions, movement, shader parameters and Y sorting. See `candidate.patch`; source manifests were checked before and after sampling without drift.

| Metric | Shared material, shadows visible | Same source, only shadows hidden |
| --- | ---: | ---: |
| Sampled frames | 1092 | 1333 |
| Mean frame interval (ms) | 18.322450 | 15.004080 |
| P95 frame interval (ms) | 32.069 | 27.958 |
| Mean draw calls | 334.170330 | 155.660915 |
| P95 draw calls | 379 | 199 |
| Mean measured render CPU (ms) | 7.678524 | 5.640187 |
| P95 measured render CPU (ms) | 12.569000 | 10.483000 |

This is **one run per variant**, not a stable/repeated performance conclusion. Removing the shadows reduced mean draw calls by about 178.51 and mean frame interval by about 3.32 ms in this run. It identifies shadow rendering as a promising optimization target; it does not justify removing the visual feature. Neither candidate meets the P95 16.67 ms frame budget, and GPU timings remain unavailable.

## Conditions and validity

- Godot 4.7.2 official editor executable; Windows; Intel UHD Graphics 630; Compatibility with ANGLE; Dummy audio. Not a release export, mobile-device result, or real audio measurement.
- 1280×720, VSync disabled, uncapped; unchanged QA `stress_180_fixture`, seed 1117; 10-second warmup followed by 20-second sampling per fresh process.
- Same artificial pressure configuration: 180 high-HP enemies, four rank-5 awakened arts, four rank-5 wicks, invulnerability and ordinary spawn suppression.
- All population observations show 180 active enemies (77 control records, 78 candidate records). CPU-estimated visible ranges: 166–180 and 164–180. Actual sampling durations: 20.008140 and 20.000485 seconds.
- The original state-driven input policy runs in real time. This is not identical frame replay; final simulation times differ slightly (29.0833 vs 29.1500 seconds). Final screenshots are rendering evidence, not same-state pixel equivalence tests.
- Coordinator confirmed root, settings, result and QA engine sessions were idle and suspended before sampling. No other engine was started by this thread. The exclusive window was released immediately after completion.
- Both variants passed import, lint and validate; zero errors/warnings. Candidate scene inspection preserved node paths. All raw capture logs passed the shared strict diagnostic checker. No new collision test was run for the invisible-shadow ablation; physics code/resources were unchanged.
- Full source manifests, raw per-frame measurements, population records, original logs, PNGs and the one-line patch are retained. Runtime paths in these records refer to the actual isolated directories used.

## Next step, not implemented

A separate batching candidate must retain shadow geometry, color/alpha, per-actor transform, transparent overlap accumulation, recycling visibility and absolute `z_index = -1`, including ordering against other ground-layer content. Do not merge overlapping shadows into a single opaque silhouette or move them into the body sprite. First verify fixed-state RGBA and layering, then compare performance under the same conditions. Shared-material gains also still need repeat runs.
