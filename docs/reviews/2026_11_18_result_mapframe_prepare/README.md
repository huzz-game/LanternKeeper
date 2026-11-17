# MapFrame candidate — offline preparation only

Four original-reference corner contours, eight crop/coverage pairs and eight material
bindings are ready for an isolated render review. **No Godot process was started, no
production resource changed, and no visual acceptance is claimed.** Static lint checks
eight `.tres` resources and one shader with zero errors/warnings; it checks zero scenes
and does not prove shader compilation or runtime color-space behavior.

This preparation follows result commit `cf90342dcda55ac31405d2ec2dac249f8770974b`.
All six production result files were checked byte-for-byte against that commit and
remain unchanged. The completed layout evidence lives in the sibling
`2026_11_18_result_layout_cf90342` archive, including its immutable approved originals.

## Review entry points

- `offline/review/{top_left,top_right,bottom_left,bottom_right}_contour_review.png`:
  original source crop, green explicit contour, magenta excluded sample points, new
  coverage, and unchanged RGB cutout against a checkerboard. All four were inspected.
- `offline/contours.json`: exact source rectangles and independent polygon vertices.
- `offline/candidate/art/`: exact cropped RGB, authored coverage, RGBA review cutouts
  and a separate reconstructed shadow diagnostic. No original alpha is available.
- `offline/candidate/geometry_coverage.gdshader` and `materials/`: coverage-weighted
  sampling candidate. Hidden zero-coverage flower pixels do not contribute to the
  interpolation formula. Engine compilation/color behavior still needs verification.
- `offline/review/rim_shadow_asset_comparison.png`: offline assembled assets on a flat
  background, **not a game screenshot**. Corners and edge cross-sections retain their
  scale; only edge length is resampled. It is not evidence of final layout or fidelity.
- `offline/render_plan.md`: bounded swatch -> baseline/rim-only/rim+shadow sequence,
  initially two states and two resolutions per stage, followed by broader checks only
  if the render is promising. No engine window is currently claimed by this archive.
- `offline/snapshot_manifest.json`: hashes for all 51 source artifacts, unchanged
  production hashes, exact validation scope and the known limitations.

The source is the approved 1672 x 941 RGB victory reference, SHA256
`fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`.
New masks are geometric coverage, not recovered source alpha. Dark copper is retained;
no gold color-key or RGB repaint was used. Explicit excluded points have zero coverage.
A blue-dominance diagnostic found zero retained pixels in all eight pieces; this is
only a supplementary diagnostic, not proof that every antialiased edge is pure metal.
Coverage-weighted sampling prevents hidden scene colors from leaking via ordinary
bilinear filtering, but mixed RGB already present in a retained source pixel cannot
be reversed. Conservative contours can lose highlights or make angular edges.

The initial whole-reference top-band diagnostic retained the bottom of the overlapping
title plaque. It is preserved as `rejected_full_crop_plaque_contamination.png` and its
JSON reason. That approach was rejected; the current assembly uses the vetted clean
top strip. Existing corner/edge join and clipping differences remain review risks.
Neither preview is substituted for the immutable reference or a runtime screenshot.

Next integration must preserve current geometry, five-pixel content margins, the full
4096-cell world, 776 x 480 export and exact PNG bytes. The border stays outside the
SubViewport export tree. The shadow is a separate reconstruction, with its existing
baseline explicitly replaced in the shadow experiment so it is not doubled. Full-image
visual_compare keeps the original references and full coverage; **whole-screen FAIL**
and PhotoStatus tight spacing remain. No statistics/equipment/material scope is added.

These are raw preparation artifacts. Scripts retain their original build-relative
paths for provenance and are not intended to be run directly from the archive.
