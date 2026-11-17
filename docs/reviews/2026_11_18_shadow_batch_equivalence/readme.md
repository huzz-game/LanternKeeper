# Ordered enemy shadow batches — isolated visual proof

Date: 2026-11-18 (Asia/Shanghai). **Prototype only; no production merge and no performance measurements.**

The final round has **23 reference/candidate RGBA pairs, all with zero differing pixels and zero maximum error in every channel**. The final raw report is `reports_round7_scene_instances/comparison.json`. Samples are rendered by Godot 4.7.2 Compatibility + ANGLE at 1280×720 with a transparent viewport; Dummy audio and fixed 60 FPS are used for deterministic visual capture, not benchmarking. All final engine logs are retained and passed the strict diagnostic checker. Both new scene trees were inspected and their node paths asserted.

## Scope tested

The fixture uses actual pooled ShadowEnemy scenes and the original eight-point Polygon2D, actual hero and trail scenes, and source from the previous shared-material frozen candidate. Four types are round, bat, worm and mist, matching the non-moth pressure-fixture population. No live AI, collision, shader or gameplay source is overwritten.

Pairs cover four types with bodies and shadows-only; twenty overlapping enemies with bodies and shadows-only; subpixel positions; equal-Y ordering with hero and additive trail; hero on either side of the trail ordering boundary; deliberately varied shadow colors/alpha to expose order mistakes; actor hide, shadow hide and pool release; immediate release/reacquire of the same instance; all released; a fresh pool restart; scales 1.15 and 1.5028; subpixel pan; five moving states; a second simultaneously instantiated world; and freeing that other world. The last two verify scene-local mesh/instance buffers do not leak between worlds. Pixel comparisons use every RGBA pixel, no masks, thresholds, cropping or resizing. Differences from failed rounds are archived separately, including amplified diagnostic images.

## Candidate design and ordering assumptions

- The prototype adds a scene-authored `ShadowBatches` child inside the same Y-sorted enemy pool. It owns three MultiMeshInstance2D children at absolute `z_index = -1`. Existing body sprites and colliders remain untouched.
- The hero shadow and trail are independently sorted, differently colored ground content. A single fixed global enemy-shadow batch would not preserve their interleaving. Enemies are sorted by their original Y and pool order for approximate equal-Y ties, then split at those two existing boundaries into at most three ordered runs. Each batch adopts its first member's anchor and each instance retains its full original shadow transform.
- Every original eight-point polygon remains a separate translucent mesh instance. The implementation does not union overlapping shapes or flatten their accumulated opacity.
- Original Shadow nodes remain as data/visibility sources. During candidate capture their visibility layer is suppressed; actor/Shadow visibility is still respected. Reference mode restores the saved visibility layers.
- ArrayMesh geometry is triangulated once from the original points. MultiMesh and mesh resources are local to the scene to avoid cross-world data reuse.
- This prototype assumes the current fixed, nongrowing pool and the current hero/trail ground ordering boundaries. New independent `z=-1` content, arbitrary ancestry/material changes, textured polygons, HDR colors, other renderer backends and lighting modes require new checks. It is not a general canvas-order replacement.

The sorting review used the upstream [canvas culling implementation](https://github.com/godotengine/godot/blob/master/servers/rendering/renderer_canvas_cull.cpp) and [Y comparator](https://github.com/godotengine/godot/blob/master/servers/rendering/renderer_canvas_cull.h) as guidance; the local executable's actual output is the acceptance evidence. Upstream master is not asserted to be byte-identical to this installed engine build.

## Color precision investigation and preserved failures

1. `reports/`: initial fixture parse failure (`PackedInt32Array` constructor used in a constant expression) and bounded timeout. No image-equivalence result from this attempt; source and diagnostics retained.
2. `reports_round2/`: direct MultiMesh instance colors. Single-shadow reference RGBA was `[3,2,8,127]` while candidate was `[3,3,9,128]`; many pixels differed by 1–2 channel values. Failed.
3. `reports_round3/`: encode the original polygon's byte-valued color as normalized instance color. The four-type pairs matched, but twenty-overlap shadows still had 377 pixels with alpha 254 versus 255. Failed.
4. `reports_round4_single_instance_draw/`: diagnostic-only one MultiMesh draw per actor reproduced the same differences. This rejects the earlier hypothesis that grouping multiple overlapping instances into one draw was responsible. It was not a batching optimization.
5. `reports_round5_integer_color/`: preserve the polygon color as integer byte values 0–255 in INSTANCE_CUSTOM and decode by 255 in the vertex shader. All 13 original pairs matched exactly.
6. `reports_round6_zoom_motion/`: add actual presentation scales, subpixel pan and five movement states. All 21 pairs matched.
7. `reports_round7_scene_instances/`: scene-local mesh/instance buffers plus second-world creation/destruction. All 23 pairs matched; this is the final retained prototype.

The upstream [GLES canvas shader](https://github.com/godotengine/godot/blob/master/drivers/gles3/shaders/canvas.glsl) unpacks instance color/custom data from half-precision values. Integers in 0–255 are represented exactly there, whereas normalized byte fractions such as 127/255 are not. The integer-then-decode route is supported by the local zero-difference tests. No screenshot was repainted to obtain agreement.

## Artifacts and remaining work

Each round contains original logs, comparison JSON and raw PNG pairs, plus the corresponding probe sources where available. The final scene/script/shader files are stored beside the final report. `single_batch.tscn` is retained as an unused earlier diagnostic resource; final batches do not instantiate it. Source files map to `res://tools/shadow_batch_probe/` within the recorded frozen source. `source_manifest.json` identifies that source; original absolute paths remain in commands. `.gitattributes` preserves raw bytes and `archive_sha256.json` records evidence hashes.

The runtime prototype still needs isolated integration with the actual NightWorld, representative full-world image checks, applicable collision/AI regressions, and uncapped performance measurements. The fixture's sorting and buffer maintenance have not been benchmarked. Do not carry its original shadow_enemy.gd or world AI code into production: current AI fixes are owned by QA/root and must be retained. Production capture hardening and SeededRng fixes are separate work, not copied into this frozen experiment.
