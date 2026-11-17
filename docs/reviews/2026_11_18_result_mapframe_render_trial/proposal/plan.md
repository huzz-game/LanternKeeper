# Minimal layout-mode repair proposal — no engine execution yet

The failed rim_shadow images are immutable. The original overlay source, both main
scene snapshots, successful and failed wrappers, and actual framebuffers are retained.
No dispatcher changes are proposed. In particular, do not change GEN_EDIT_STATE_MAIN,
editable-instance handling, or viewport resource canonicalization.

## Concrete diff

`frame_overlay.diff` adds only nine `layout_mode = 1` declarations:
FrameDecoration root plus Shadow, TopRight, BottomLeft, BottomRight, Top, Bottom, Left
and Right. Their runtime parents are Control/TextureRect nodes, not Containers, so
these are anchored layouts, not Container layout mode2. TopLeft keeps its unanchored
fixed-offset mode0. The root's full anchors are assigned by the existing scene instance
override; its authored standalone offsets604x378 remain unchanged.

No anchors, offsets, textures, source pixels, coverage masks, shader, material or shadow
parameters change. The baseline and production stay untouched. The candidate source
assertion strips the nine inserted lines and requires the exact original text back.

Static evidence: the root's six anchor/offset overrides are identical between rim_only
and rim_shadow. Configuring nested Shadow.visible introduced nine child overrides
`layout_mode=0`, including all corner/edge controls. This is consistent with the observed
collapse; actual old internal runtime geometry was not captured, so the precise runtime
mechanism is still an inference until measured. Do not fabricate or infer those records
from screenshots as though they were direct measurements.

## Runtime verification proposal for the next authorized window

1. Before applying any repair, capture one1280 victory fixture from the preserved
   rim_only scene and one from the preserved failed shadow scene using the new geometry
   probe. Use separate output paths. This supplies the missing original ten-node runtime
   rectangles/anchors/offsets/modes/visibility without overwriting the failed images.
2. In a fresh isolated copy, apply only the explicit mode declarations. Save/inspect the
   overlay scene and the parent scene, including the unchanged15 main connections and
   overlay0 connections. Record source-state properties before and after the same nested
   Shadow.visible operation; unexpected non-visibility overrides are a failure to inspect.
3. Capture repaired rim_only and rim_shadow at the same two states/two sizes (8 images).
   Reuse the already-rendered four baseline references; do not rerender them.
4. `capture_with_overlay_geometry.gd` records all10 real runtime nodes, including the
   root, after layout and before each screenshot. `check_overlay_geometry.py` requires
   root global_rect==MapFrame, positive noncollapsed part dimensions, expected mode1
   on anchored controls, and exact equality of every rect/position/size/anchor/offset/
   layout_mode between stages. Only Shadow.visible and its derived visible_in_tree may
   change. Preserve original outer layout/data/4096-cell/export-byte checks as well.
5. Inspect actual corners, joins, highlights and shadow. Keep shader and swatch thresholds
   unchanged. Any genuine script/shader, pixel or export failure stops the engine batch.
   A shader swatch pass does not certify this separate layout fix or full visual fidelity.

## Black outer frame and pre-existing feedback issues

For all four rim_only comparisons, every changed framebuffer pixel is inside the exact
MapFrame control box. There are zero changed pixels outside it, including the existing
outer shadow. The loaded StyleBox background RGB, shadow_color, shadow_size3,
shadow_offset0 and corner radius18 are identical to baseline. The new Shadow TextureRect
is hidden in rim_only. Thus no newly enabled shadow explains the visible outer band.
Removing the old2px border and laying the sampled gold inward can expose more of the
same dark base inside the control; this is a geometric/material observation to inspect,
not permission to brighten it or alter the reference colors.

The1672 victory empty PhotoStatus focus outline is present in baseline and all candidates;
its full region is byte-identical. The fixture reuses one page: the previous save_failed
state focuses PhotoStatus, then fill() clears text and retains that still-visible focus.
This explains its occurrence in this capture sequence. It does not prove a similar real
UI transition cannot expose the same issue. Likewise the1280 long feedback truncation is
already in baseline and unchanged. Both remain defects/limitations recorded separately,
not a new frame improvement or a reason to ignore the full-image visual FAIL.
