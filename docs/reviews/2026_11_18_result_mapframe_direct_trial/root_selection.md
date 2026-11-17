# Root selection after visual review

Root reviewed both sizes and both states and selected `direct_rim` as this local
map-frame correction. Keep the existing 3px StyleBox shadow.

`direct_shadow` is not adopted: geometry is now correct, but there is insufficient
visual justification to replace the existing shadow, and the reference metrics
slightly regress. It remains preserved as an unused candidate.

This local choice does not pass the strict full-page gate, which remains FAIL.
It also does not authorize treating the controlled fixtures as natural gameplay
or release evidence.

Next offline preparation is `build/result_landscape/map_frame_preparation/minimal_production`:
27 prospective files (16 RGB/coverage PNGs, 8 materials, shader, 9-node prefab and
minimal host patch). The unused Shadow node/reference and diagnostic assets are
removed. Host retains all original Inset properties except four old border widths
2→0; the original 3px shadow is retained. New shader UID will be engine-generated.

Two separate gates are prepared and have NOT run:

1. `minimal_equivalence_2c191ed1`: old frozen GD, four selected screenshots must
   match every RGBA value and PNG export byte after trimming unused resources.
2. `production_gate_11bdd400`: snapshot a22626aa991a0a57d6af66af82654952979ab28a
   includes root's independently approved PhotoStatus GD/test fix. Full project,
   relevant tests, standalone/fuzz and four result states at two sizes are planned.

No production host, prefab or material has been changed at this stage. The new
PhotoStatus behavior cannot excuse any failure in the first exact-RGBA gate.
