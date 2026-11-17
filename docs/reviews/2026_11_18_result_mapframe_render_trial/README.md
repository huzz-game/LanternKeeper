# MapFrame render trial — swatch passed, shadow candidate rejected

The single-variable import retry passed. All eight reference cutout caches now exactly
preserve full source RGBA, including transparent RGB. All eight rendered swatch pairs
and the filtering fixture have maximum channel delta **0**. Only the eight reference
`process/fix_alpha_border` settings changed for that retry; original shader, source RGB,
coverage polygons, swatch geometry and thresholds stayed fixed. The earlier failed
swatch remains unchanged in the sibling `2026_11_18_result_mapframe_swatch_failure`.

The subsequent result trial produced twelve actual framebuffer screenshots: baseline,
rim_only and rim_shadow, each victory/save_failed at1280x720 and1672x941. It also wrote
twelve776x480 PNG exports through actual mouse -> action signal -> isolated snapshot
handler. This is a controlled3400-illuminated-cell UI fixture, not natural victory or
production controller proof. No production files were changed or backfilled.

**Rim-only is pending root review; rim-shadow is rejected. Whole-screen visual FAIL.**
The shadow-stage corners and edges visibly collapse into the top-left. The outer
controls, equipment,4096-cell hashes and exports remain unchanged, but those checks
did not include new overlay internals and therefore cannot establish its layout health.
Do not describe the shadow stage as a valid shadow-only A/B or a passed layout.

## Actual image entry points

- `raw/phases/baseline/controlled_full_victory_1672.png`: includes the pre-existing
  empty PhotoStatus focus outline from the reused-page fixture.
- `raw/phases/rim_only/controlled_full_victory_1280.png` and
  `controlled_full_save_failed_1672.png`: root observed improved metal corner form,
  but has not accepted integration; dark base, joins and clipped highlights remain.
- `raw/phases/rim_shadow/controlled_full_victory_1280.png`: the visible collapsed
  decoration. All four failed-stage original images are retained without replacement.
- `raw/swatch.png`, `raw/cache_pixel_check.json`, `raw/swatch_audit.json`: passed
  single-variable import/swatch retry, distinct from the failed layout trial.

## Checks and limits

For all eight candidate-to-baseline pairs, measured original control geometry and
equipment fields are identical. Progress has4096 cells and identical hashes, the full
world rectangle is preserved, and each PNG export is byte-identical across stages.
Main-scene15 connections match baseline; overlay10 nodes/0 connections were inspected
separately using real PackedScene serialization semantics. These are structure/data
checks, not a substitute for actual overlay runtime geometry or visual review.

Rim-only changes are wholly inside the MapFrame control box:15482 pixels at1280,
27095 at1672, identical counts for both states. Outside pixels and maximum delta are0.
The loaded background color, shadow color, shadow_size3, shadow offset0 and corner
radius18 match baseline; its new Shadow node is hidden. Thus the exterior dark shadow
is unchanged. The inward gold profile and removed old2px border expose the existing
dark base differently inside the control. No brightness/color adjustment was made.

The PhotoStatus region, including focus outline, has0 changed pixels across all pairs.
The empty1672 victory outline is already visible in baseline. The capture reuses a
page: save_failed focuses PhotoStatus, then fill() clears its text but leaves the
still-visible control focused. Root records this as a real fill-state-refresh defect
to fix separately. The1280 long-feedback truncation and text-glyph photo icon are also
deferred issues; none is credited as a frame improvement or silently hidden.

## Strict original-reference comparison

The unchanged native1672x941 originals and original comparison configuration were used.
No exclusions, alignment, recoloring or relaxed thresholds were introduced.

| Stage | Victory MAE | Save-failed MAE | Strict gate |
| --- | --- | --- | --- |
| Baseline | 29.70660 | 30.87289 | FAIL |
| Rim only | 29.59759 | 30.77727 | FAIL |
| Rim + shadow, rejected | 29.82700 | 31.00030 | FAIL |

All six full reports, difference/overlay/heatmap/coverage images are archived. These
numbers are not completion percentages and cannot rescue the collapsed shadow layout.

## Failure preservation and smallest repair proposal

The Python wrapper initially failed reading Chinese JSON with default GBK after four
successful baseline renders. The source and `report_failed_gbk.json` are retained.
After explicit UTF-8 repair, a wrapper assertion incorrectly expected inspect_scene
to expand an instanced PackedScene. That source and `report_failed_packed_inspect.json`
are also retained. Corrected verification inspected the main attachment and overlay
tree separately; the baseline was not rerendered and the rim was not attached twice.

Actual static delta: root FrameDecoration anchors/offsets did not change. Configuring
nested Shadow.visible serialized9 internal `layout_mode=0` overrides, including the
anchored corners/edges. This is consistent with the visible collapse. Old internal
runtime rectangles were not captured, so exact runtime causality remains to verify.

`proposal/frame_overlay.diff` adds only9 explicit `layout_mode=1` declarations on the
root and anchored children. Fixed-offset TopLeft remains mode0. No anchors, offsets,
art, material or shader change; no dispatcher modification. The coordinator approved
the next diagnostic plan, but it has **not run**: old rim/old failed shadow each one
1280 frame to measure internals, then repaired versions eight frames. Existing four
baseline images stay frozen. `proposal/capture_with_overlay_geometry.gd` records all10
runtime nodes; its gate requires exact geometry and only Shadow visibility changing.

`manifest.json` maps200 original files to exact SHA256/size. Raw histories retain their
original statuses and paths. `raw/phases/visual_review.json` is the final review status;
the earlier `captured_12_pending_visual_review` report describes collection completion
only. Sources remain under `docs/.gdignore`; this archive is not imported production art.
