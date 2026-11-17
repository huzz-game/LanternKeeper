# Actual warning rendering: four controlled frames

Source is warning candidate `9205602` on frozen base `cca4deefa219392ba9c75681fb4ea1a5775775ee`; no timer fix is present. Both cases use real NightWorld rendering, with **no `_draw_warning_circle` override**. Boundary uses the production world with hero (900,0); obstacle uses the fixed 140×140 StaticBody2D fixture centered at (310,0), hero (0,0). Seed 8821, depth 8, eye at 20% HP; physics/gameplay are controlled by the fixture, not natural play.

Each case captures half of the one-second windup (0.5s) with one Boss and no ring enemies, then 1.001s with six spawned enemies. Every PNG is an unedited engine viewport image after `frame_post_draw`, 1280×720, Compatibility renderer / `opengl3_angle`, Dummy audio. The successful processes awaited `AudioManager.shutdown()` and recorded drained=true without engine diagnostics. No performance conclusion is drawn.

## Preserved attempts

- `v1`: direct SceneTree entry eagerly compiled typed project dependencies before autoload registration; Settings was unresolved, followed by null-instance and leaked-resource errors. No screenshot was produced. Original driver, complete diagnostics and empty capture manifest are retained. It is a failed QA entry, not a rendering pass.
- `v2`: deferred loading of a typed RefCounted worker fixed the entry. Four frames succeeded. With the original F6 zoom 1.15, the lower warning outlines were partly outside the viewport. This limitation is preserved; these frames are not claimed as full framing acceptance.
- `v3`: same production drawing, inputs and state sequence, with **fixture-only camera zoom 1.0** for full framing. Production camera/scene files were not edited. This intentional framing change is recorded in the plan and each frame's camera metadata; it is not a claim that production camera framing was repaired.

## Observed v3 images

All six ring outlines are visible. Three lime-green worm slots and three gold round-enemy slots are distinguishable, with the half-windup progress arc visible. The large gold warning belongs to the Boss itself. The obstacle fixture's translucent red rectangle remains visible as context; its right-hand slot is planned beyond the blocker before warning drawing. Boundary slots are clamped before drawing. In the corresponding spawn frames the warning circles disappear and enemies appear at those planned foot anchors; the purple circle is the existing cast burst effect.

`v3/captures/capture_manifest.json` records source scene, cast time, camera position/zoom, world-to-canvas matrix, slot kinds/world/screen coordinates and actual spawned feet. `geometry_checks.json` verifies six matching world and screen foot positions per case and full ring bounds at zoom 1.0. These numeric checks supplement direct inspection of all four PNGs; they do not replace it.

This is controlled world-level warning/placement evidence, not HUD acceptance, approved full-page UI comparison, natural battle evidence or commercial final acceptance. Default zoom 1.15 can still clip a lower ring in this viewport composition. Final graphical approval remains with the coordinating review.
