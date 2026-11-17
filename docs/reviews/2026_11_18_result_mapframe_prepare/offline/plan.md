# MapFrame material-only candidate — offline plan, not rendered or approved

## Fixed scope and source

Base product commit: `cf90342dcda55ac31405d2ec2dac249f8770974b`.
Only MapFrame double gold rim, four inward ornamental corners and shadow may change.
Keep the current MapFrame and FlowerMap rectangles, five-pixel content margins,
776 x 480 SubViewport, full 4096-cell world, export bytes, data flow, labels, focus,
PhotoStatus, equipment and statistics unchanged. No production edits or engine run
are authorized for this preparation. Performance A/B has priority over asset work.

Approved texture source: `docs/production/reference/result_victory_landscape_proposal.png`,
1672 x 941 RGB, recorded SHA256
`fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`.
Reverify this hash only after the performance window is released. The original stays
immutable and remains the strict acceptance reference. No generated replacement art.

## Proposed separation

1. Straight rim: inspect the previously surveyed top `(170,201,110,10)`, bottom
   `(180,691,120,10)`, left `(79,300,11,240)` and right `(859,300,11,240)` source
   rectangles at native resolution. These are survey bounds, not approved cutout
   masks. Use only verified metal cross-sections; exclude adjacent map/purple pixels.
   Preserve each side's own RGB and highlights. Scale the long axis only, and map
   native-reference thickness to the current logical canvas; do not mirror one side.
2. Corners: independently trace outer and inner metal contours within the surveyed
   TL `(79,201,60,60)`, TR `(810,201,60,60)`, BL `(79,640,60,60)` and BR
   `(810,640,60,60)` bounds. Preserve the inward notch/ornament, not just a rounded
   rectangle. Use four explicit coverage masks; never paste the rectangular samples.
   A retained pixel must be inside the audited metal contour, including its dark
   copper groove. Interior flowers, grass, trees and exterior painted background
   must have zero coverage. The existing eight disconnected AtlasTextures are not
   an approved ready-made frame and will not be wired wholesale.
3. Flattened edges: the RGB reference has no independent alpha. New coverage masks
   are authored geometry, not recovered original alpha. Retain uncontaminated source
   RGB only; exclude ambiguous mixed scene pixels rather than color-keying gold or
   painting over them. This can lose edge detail and is a review risk. Do not claim
   exact restoration until actual rendering demonstrates it. If a corner cannot be
   separated cleanly, mark it blocked for review rather than import the contamination.
4. Shadow: keep it separate from the metal RGB. Flattened shadow pixels also mix the
   reference background and cannot provide original alpha. Prepare an explicitly
   reconstructed contour shadow in display space, with documented extent/opacity,
   initially retaining the current shadow as a comparison. Do not bake reference
   background pixels into the shadow. Assess shadow as a separate delta after rim.

## Candidate structure

After release, prepare only an isolated source snapshot plus a declarative scene-op
plan. Prefer a display-only decoration overlay sibling of the live map, contained in
a preauthored scene; mouse_filter=IGNORE and no process/input script. Static nodes and
materials are serialized in .tscn/.tres with the Godot dispatcher during the later
authorized engine window. Keep the existing PanelContainer layout contract and map
snapshot path intact. No render frame pieces may enter the SubViewport export tree.

The exact overlay/StyleBox integration remains a structural candidate until inspected
in Godot. A material must not accidentally affect the subtree or tint live map pixels.
Sampling must clamp to the interior of each source rectangle with a half-texel guard;
corner masks are independently inspected on contrasting backgrounds. This guard is
asset sampling only and is never a mask on the full-screen acceptance comparison.

## Deliverables before a render window

- Immutable source/hash manifest and all exact sample rectangles.
- Four explicit corner contours and coverage masks, with per-corner annotated review
  images showing both included and excluded pixels; mark antialias ambiguity openly.
- Straight strips and transparent-background candidate previews, clearly labeled
  offline asset diagnostics, not game screenshots or approved production assets.
- Independent candidate resource list and proposed scene operations; no production
  attachment. Preserve raw source RGB and report any resampling and authored alpha.
- Rim-only and rim-plus-shadow staged experiment plan, with existing geometry fixed.

## Later engine checks, only with a released window

Inspect scene paths and static connections, run lint/import/validate and focused tests.
Use the same seeded/controlled datasets, three states and two resolutions as before.
Compare baseline -> rim-only -> rim-plus-shadow separately. Require identical geometry,
4096-cell data and equipment fields, identical exported PNG bytes, and no changed
pixels outside the declared display-frame/shadow footprint. Inspect corners at native
scale for flowers, purple rectangles, halos, seams or clipped gold. Full-reference
visual_compare uses unchanged originals with no exclusions, alignment, color correction
or threshold relaxation. Whole-screen FAIL and the tight PhotoStatus spacing remain
until actually resolved; numerical improvement is not an acceptance percentage.
