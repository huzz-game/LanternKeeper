# Minimal next render batch — requires a new engine window

Status: four corner annotations, eight isolated coverage masks/crops and material
bindings prepared offline. No production scene attachment, import or engine execution.
Local shader lint is not proof of shader compilation or color-space equivalence.

## Material behavior and asset boundaries

`candidate/art/*_rgb.png` are exact RGB crops from the immutable approved original.
`*_coverage.png` are eight separately authored geometry masks, not recovered alpha.
The four corners have distinct contours, preserving inward metal notches and dark
copper. No rectangular flower/background patches are connected. Source crops retain
hidden RGB to allow auditing; coverage must be applied before any filtering.

`candidate/geometry_coverage.gdshader` implements coverage-weighted bilinear sampling:
four nearest RGB/mask taps, RGB weighted by coverage, then unpremultiplied output.
A zero-coverage flower texel contributes zero color even when sampled across an edge.
Sampling clamps at source texel centers. This is asset sampling, never an acceptance
comparison mask. The eight ShaderMaterials bind each crop and mask independently.
Keep decorative controls white-modulated; the shader intentionally emits sampled
color without applying game lighting. Verify engine source-color behavior explicitly.

The unmodified local Godot dissolve/blur examples informed sampler/mask syntax;
the coverage-weighted interpolation is new candidate logic. No scene builder or
runtime node construction is introduced. The separate shadow image is a geometric
diagnostic (sigma2 native px, y+2, opacity0.55), not original shadow extraction.

## Proposed scene structure, to serialize later with dispatcher

Take a fresh isolated frozen production snapshot and isolate APPDATA/TEMP. Apply the
candidate only there, with paths relocated into a dedicated result/frame_candidate
folder. Create a reusable static decoration scene containing a Control root, optional
Shadow TextureRect, four corner TextureRects and four edge TextureRects. All use
mouse_filter=IGNORE; no process/input scripts, signals or gameplay references.

Instantiate the decoration as a sibling overlay of MapFrame, after the live map in
draw order; its exact parent/anchoring must be inspected before execution. Do not add
it to the map SubViewport or change MapFrame's five-pixel content margins. Preserve
MapFrame=(61,155,604,378), FlowerMap=(66,160,594,368) at logical1280, and all other
layout/control bounds. A display-only StyleBox replacement can suppress the old rim
while preserving its content margins, background and baseline shadow. In rim+shadow,
replace that baseline shadow explicitly rather than silently stacking two shadows.

Four corner extents: 60 source pixels *1280/1672 =45.933014 logical pixels, uniformly
on both axes; sides keep cross-section thickness at the same scale and stretch only
their length between corners. Use each side's own crop and highlights. Corner/edge
source offsets include transparent margin; align gold cross-sections, not merely the
rectangles. Existing offline assembly shows join/cropping differences, especially
bottom corners, so no seam-free claim is made. Resolve these in the isolated scene
without moving the live map or enlarging the world export.

## Bounded rendering sequence

1. Import/lint candidate, inspect static paths and resource bindings. Probe shader
   compilation plus a 1:1 color/coverage swatch first. If coverage or source RGB
   behavior is wrong, stop before full screenshots. Keep the failure log.
2. Frozen baseline, rim-only, then rim-plus-shadow. Initially capture one controlled
   victory and one save-failed feedback state at1280x720 and1672x941: four images
   per stage, twelve main images total. Same seed/data for each matched comparison.
3. Keep full framebuffer images; derive corner crops only for diagnosis. Check metal
   thickness, both rims, all four inner notches, source RGB halos, missing highlights,
   corner/edge joins and separate shadow footprint. No concepts/composites count as
   actual game evidence. If clearly worse or contaminated, reject without broad tests.
4. Only a visually promising candidate expands to three states x two resolutions x
   two datasets (12 matched pairs per candidate), focused behavior tests, full scene
   validation and actual export action. Assert identical layout/data4096/equipment,
   identical exported PNG bytes and zero changes outside the declared MapFrame/shadow
   display footprint. Keep PhotoStatus's existing tight-spacing issue disclosed.
5. Native full-reference visual_compare keeps all original hashes, full coverage,
   thresholds and alignment unchanged. All whole-screen gates remain FAIL until
   independently passed. No production backfill or commit follows automatically.

## Known rejected diagnostic

`review/rejected_full_crop_plaque_contamination.png` retains an initial failed offline
assembly: a continuous reference top-band mask also captured the overlapping title
plaque. It was rejected. Current `rim_shadow_asset_comparison.png` assembles only the
independently masked clean strips and four corners; it contains no title plaque.
This is a lesson about source sampling, not a production defect or a passed render.
