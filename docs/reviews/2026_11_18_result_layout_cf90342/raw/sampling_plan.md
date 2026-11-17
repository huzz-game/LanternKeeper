# Original-reference frame sampling — review only

The immutable approved victory PNG (1672x941 RGB) is copied byte-for-byte into the isolated
art/reference_frame_samples directory. SHA256:
fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe.
The original under docs/production/reference remains the acceptance reference, never replaced.
Eight AtlasTexture resources are prepared but not connected, imported or engine validated.
Each uses filter_clip=true. Source rectangles are listed in sampling_manifest.json.

| Sample | Rect2(x,y,w,h), native pixels | Use |
|---|---|---|
| map_top | 170,201,110,10 | Stretch along length only; retain original cross-section RGB |
| map_bottom | 180,691,120,10 | Includes original copper/gold/dark lower edge |
| map_left | 79,300,11,240 | Vertical straight rim, no map interior |
| map_right | 859,300,11,240 | Vertical straight rim, no map interior |
| equipment_top | 1125,360,82,10 | Candidate from dandelion slot, check icon glow at full scale |
| equipment_bottom | 1125,480,82,10 | Candidate lower edge, separate from rank dots |
| equipment_left | 1094,390,11,69 | Candidate side edge |
| equipment_right | 1226,390,13,69 | Candidate side edge |

Map corner survey rectangles: TL(79,201,60,60), TR(810,201,60,60), BL(79,640,60,60),
BR(810,640,60,60). All contain fake map foliage inside the curved frame. None is made
into a connected corner asset. Equipment survey corners(1094,359,28,28),
(1211,359,28,28),(1094,463,28,28),(1211,463,28,28) may include icon glow/stems.
Wick top-right corners contain rank badges, so cannot serve as blank frame corners.

A complete frame would use eight static pieces or a local UV sampler, with explicitly
reviewed corner contour alpha. The texture RGB must not be recolored. A simple rounded
rectangle mask does not reproduce the map frame's inset ornamental contour; color-keying
gold would erase dark copper and shadow. The flattened RGB source also cannot recover
original independent alpha at antialiased edges. These limits remain visible differences,
not an excuse to paste background/map/icon/text pixels into dynamic UI.

Do not use one ordinary NinePatchRect with large margins: draw_center=false removes only
the center tile; the side strips can still include the fake map/icon band needed to cover
large corner radii. Do not stretch border thickness. Do not silently mirror highlights
from one side onto another. Keep all dynamic data/icons/text/rank controls independent.

This batch's first engine phase will assess layout with existing frame materials. These
sample resources are a reviewable next material proposal, not a claim that frames match.
Full-reference comparison has no mask, registration, recoloring or substituted reference.
