# Independent BloomField mask candidate — not adopted

Source is the released `cca4deefa219392ba9c75681fb4ea1a5775775ee` detached checkout.
Baseline/candidate snapshots were initially byte-identical (1465 included files); manifests
are in this directory. No production runtime file was changed and no engine was launched.

Candidate changes only `game/bloom/bloom_field.gd`: a separate PackedFloat32Array records
last RF mask writes. Growth, decay, clock, due-order, signals, scanning and redraw stay intact.
Changed red values write the Image; upload occurs only when a write is pending. Pending is
retained if the existing null-texture guard prevents upload. Reset initializes black RF image,
zero cache and clear pending after creating a synchronized ImageTexture. External direct writes
or same-length replacement of public visual_growth remain supported, including tick(0) while
bloom_due is in the future. External mutation/replacement of private _mask is not a current
supported caller; do not silently broaden this optimization to those paths.

Three candidate regression tests were added in `tests/test_bloom_mask_sync.gd`: direct growth
edits and return-to-zero, full array replacement/resized/cave reset, delayed growth plus decay.
They compare exact Image.FORMAT_RF bytes against the public PackedFloat32Array, not cache fields.
Offline full-project lint passed with zero errors/warnings. Tests have not been run; no test UID
has been generated yet. Copy identical test/helper files to baseline before comparative checks.

Remaining work, only during an assigned engine window:

1. Bounded isolated import of each snapshot; candidate validate and 106 expected root tests.
   Preserve any failure. Generate/copy legitimate test UID with the script; no fabricated UID.
2. Create a common rendered comparison driver using the existing preauthored BloomField scene.
   Capture reset/empty, direct growth writes, full replacement, repeated unchanged ticks with
   continuing lighting/sway, return to zero, delayed polygon wave, erosion/decay, resized reset,
   meadow/cave, and null-texture/deferred-restoration. Compare original public state arrays,
   clocks/count/signals, full RF Image bytes and same-state full RGBA at 1280 and 1920.
   The old flower-cache capture helper does not flush mask after direct growth writes; it is
   insufficient for this candidate and must not be reused unmodified as mask-upload proof.
3. Upload-call counts, if useful, belong only in an isolated diagnostic copy, not timed sources.
4. Only after state/pixel equivalence, consider a release-template performance comparison with
   the same protocol and source provenance. Never infer benefit from fewer API calls alone.
5. Do not combine enemy uniform or redraw optimizations into this experiment. Do not change
   frame budgets, visual references, bloom rules, pool behavior or production source meanwhile.
