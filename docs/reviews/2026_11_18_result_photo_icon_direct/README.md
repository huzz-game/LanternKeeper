# Original-pixel PhotoButton icon — offline candidate

No new image generation, production attachment or engine execution occurred.
The immutable approved original remains byte-identical to SHA256
`fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`.

`photo_rgb.png` is an exact native-pixel RGB crop at x375,y714,w49,h42 from that
reference. Pixel-array equality against the reference is asserted in prepare.py.
The crop includes a narrow allowance for the dark outer contour/shadow. Its
49×42 canvas is not a claim about the gold frame's own bounds. At the original
1672 page scale it stays 49×42; at logical 1280 it is uniformly 37.512×32.153.
Do not force it to a square or stretch it based on the earlier 61×55 crop canvas.

`photo_coverage.png` is a separately authored outer-silhouette polygon with 8×
coverage sampling. The interior is fully covered so all original dark-brown
inset, two dots and mountains remain. It is NOT recovered original alpha. The
approved reference has RGB only; its outer shadow is already mixed with wood.
The current contour includes some of those mixed dark-brown pixels. Therefore a
wood seam or dark halo may remain on a differently textured button. If that
cannot be hidden by faithful placement, report the limitation; do not recolor,
invent transparency or call the cutout accepted.

`contour_review_10x.png` draws the authored contour over a nearest-neighbor
enlargement for inspection. `checker_review_10x.png` and
`authored_coverage_preview.png` are diagnostic composites, not game screenshots.
`reference_nearest_10x.png` is an inspection enlargement only. None replaces the
original approved reference or changes visual comparison masks/thresholds.

`geometry_coverage.gdshader` is copied byte-for-byte from the map candidate's
coverage-weighted four-tap sampler. It can combine exact RGB with this independent
mask without hidden background RGB leaking through interpolation. This icon's
own engine import/filtering and compositing have NOT yet been validated. If a
cutout preview is imported as a test oracle, use the already established
fix_alpha_border=false rule and validate the imported RGBA pixels.

Pending: root contour review, approved placement/aspect, actual PhotoButton
compositing at both resolutions, boundary/wood-seam review and provenance/license
registration by root if adopted. Shared production/license files were not edited.
