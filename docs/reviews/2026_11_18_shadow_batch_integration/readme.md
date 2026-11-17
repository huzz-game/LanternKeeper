# Ordered shadow batches: sibling integration and lifecycle checks

2026-11-18, Asia/Shanghai. Isolated prototype only. No live rendering or AI changes and no performance samples.

The sibling-layer fixture passes 27 reference/candidate image pairs with every RGBA pixel equal. Actual NightWorld integration passes two full-world pairs (first and tenth run), also with zero differing RGBA pixels. Ten actual application start_run / _show_menu cycles retain the same world instance and all 184 pool-node IDs, with active counts alternating 180 and 0. Final rendering logs contain no engine diagnostics under the strict checker. Lint and validation report zero errors and warnings; scene path and connection inspection assertions are in scene_assertions.json.

## Structural correction

The earlier prototype in ../2026_11_18_shadow_batch_equivalence placed a static batch node inside EnemyPool. That changes each enemy's get_index(), which is used by its avoidance-direction choice and sprite bob phase. This version places ShadowBatches directly in NightWorld, after TrailRecorder and before EnemyPool. Enemy child indices remain 0 through 183. No enemy movement or physics implementation is changed. The integrated scene was changed using scene_batch and checked using inspect_scene.

Three scene-authored MultiMesh nodes preserve the existing Trail/Hero ordering boundaries. Geometry and separate translucent instances retain the previous integer INSTANCE_CUSTOM color encoding. Mesh/instance resources remain scene-local. The actor list, ordered-array capacity, dictionary keys and comparison Callable are prepared at binding; sync updates existing entries and buffers without explicitly creating nodes, materials or arrays. This is a source-level property, not an allocation-profiler result or performance claim.

The component checks the sibling anchors, Y-sort boundaries, anchor order, fixed pool size, original polygon geometry and z behavior, and unknown z=-1 canvas content. It audits at binding and on tree structural changes. Unsupported state restores original shadow visibility layers and empties all batches. The fixture deliberately changes the Hero sort boundary, explicitly audits, verifies fallback, then recovers. Arbitrary property-only scene mutations require explicit audit_contract(); this is not a universal observer of all CanvasItem properties. Other materials, textured polygons, different ancestry/modulation/lighting conventions, additional sorting boundaries, HDR and renderer backends need separate validation.

## Capacity failure and production lifecycle

Round 8 creates a second full 184-enemy fixture alongside the first. Godot reports: Too many instances using shader instance variables; maximum items supported is 4096. The run fails immediately under the strict diagnostic policy. Its log and source remain in reports_round8_sibling_contract. This means two full 184-object worlds are **not supported by this tested shared-material setup**. No global capacity setting was increased and this failure is not excused.

Round 9 uses 184 objects in the first world and four in the second to test scene-local buffer independence. This proves only that smaller simultaneous-world coverage, not 184+184 support. The 180-enemy overlap test runs after the small second world is freed.

The actual application has one static NightWorld, an EnemyPool with initial_size=184 and grow=false. start_run resets its session and starts that existing world; _show_menu stops it without creating another. Round 12 renders ten of these real cycles. All twenty lifecycle records have one identical world ID and one identical ordered set of 184 node IDs. Active states have 180 living enemies and 180 batch instances; menu states have zero of each. There are four additional resident, inactive pool objects in the active state, and all 184 remain resident in the menu. No instance-buffer capacity error accumulates. This verifies resident-node reuse on the actual restart/menu path; engine slot identifiers were not exposed or measured, and creation/destruction of ten full worlds is not claimed. A future transition that keeps two full worlds alive needs a material fallback or correctly ordered lifetime management before release.

## Rendering conditions and results

- Godot 4.7.2 official ed1daf0bf001b61586d9930840f2f1394092c079, Windows.
- Actual rendering method gl_compatibility, driver opengl3_angle, Dummy audio, fixed 60 FPS for deterministic snapshots only.
- Fixture viewport 1280x720, transparent background, HDR2D false, MSAA2D 0; project feature list [4.7].
- Measured feature flags: editor/debug/windows true; template/release/linux/web/mobile/forward_plus/gl_compatibility false. The false OS feature flag does not override the renderer API's actual gl_compatibility result. These are editor-executable checks, not release-template checks.
- Round 9: 27 pairs, including four enemy types, color/alpha order probes, subpixel pan, presentation scales, moving states, scene independence, 180 overlap, all released, fallback and recovery. All RGBA differences zero, no pixel exclusions or tolerance.
- Round 12: first and tenth actual main-scene run, 180 enemies, full 1280x720 opaque frame and HUD. Processing is held only during each controlled reference/candidate capture. Both pairs have zero differing pixels. Screenshot inspection confirms the expected populated world; the dense grid is a test arrangement, not a new spawn design.

## Evidence map and retained failures

- reports_round8_sibling_contract: failed 184+184 capacity test and source.
- reports_round9_sibling_contract: successful 27 pairs, actual feature flags and viewport, exact fixture source.
- reports_round10_actual_lifecycle: early SceneTree script dependency compilation failure (NightWorld refers to Settings before autoload symbols are registered).
- reports_round11_actual_lifecycle: the equivalent early dependency failure through typed ShadowEnemy.
- reports_round12_actual_lifecycle: use dynamically loaded scene objects typed as Node in the launcher; strict successful ten-cycle log, full per-cycle object IDs, two raw image pairs and comparison report. Production world/enemy scripts were not changed to address launcher ordering.
- prepare_integration: retained rejected dispatcher argument scene_to_instance, then successful corrected instance_scene_path operation, lint, validation and scene inspection logs.
- integrated_source: exact candidate component, fixtures, integrated NightWorld and the relevant frozen app/pool/enemy sources. These are evidence copies, not files to blindly overwrite live code with.
- source_manifest.json: original frozen shared-material source identification; the earlier material archives contain its baseline provenance. New component/fixture files and the integrated scene are included here.
- run_equivalence.py and run_integration.py: capture/comparison runners. Embedded paths identify the original isolated workspace; rerunning requires an equivalent source checkout and fresh output paths.
- .gitattributes and archive_sha256.json preserve and identify raw evidence bytes.

## Remaining gates

This historical frozen source predates the new QA avoidance fix and the production SeededRng correction 51aeefe. Neither was transplanted into this experiment. Final baseline/candidate performance runs must be frozen anew from the same updated AI and shutdown code, differ only in rendering, and run in the coordinator's exclusive window. No 60 FPS pass or net speedup is inferred here. Production merge remains pending that measurement and review. The current live foliage distribution and shader remain owned by the coordinator.
