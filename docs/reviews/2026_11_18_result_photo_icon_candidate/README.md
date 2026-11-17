# PhotoButton icon candidates — 2026-11-18

Status: v1 rejected; v2 is a review candidate only. Neither is attached to production.

The approved source is `docs/production/reference/result_victory_landscape_proposal.png`,
SHA256 `fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`.
The exact diagnostic crop is `(370,708,431,763)`; its wooden background is part of
the reference, not an icon alpha channel.

## Existing atlas review

`result_parts.png` and `footer_icons.png` have no suitable photo symbol. The seven
additional atlases are shown and labeled in `existing_atlas_survey.png`.
`settings_components.png` does include a picture with vibration waves, but its
bright yellow thick frame, one sun and mountain proportions differ from the
approved copper-gold icon with two dots. It was not silently substituted.

## Generated outputs

Used the built-in `image_gen` tool, with `transparent_background: true`; exact
prompts and references are recorded in `prompt.txt`, `prompt_v2.txt`, and
`provenance.json`. Generated PNGs were copied byte-for-byte. No alpha threshold,
background removal, recoloring, trimming or resampling was applied.

- v1: rejected for broad translucent haze and heavy frame. The alpha bounding box
  reaches every image edge and 3,160 boundary samples are nonzero.
- v2: visible haze is removed and open-interior sample alpha is zero. It remains
  imperfect: a boundary pixel has alpha 1 and faint isolated pixels enlarge the
  alpha bounds. Frame thickness, sun size and copper contour/shadow are not an
  exact match to the approved crop. It has not had a button-scale engine review.

`alpha_audit.json` records exact RGBA dimensions, alpha counts, samples and hashes.
This is evidence of the actual output, not a visual acceptance percentage.

The frame experiment and production result scenes remain unchanged. Shared asset
license/AI disclosure registration belongs to the root chat and is still required
if this candidate is adopted.
