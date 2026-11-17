# Bloom mask cache: exact-state/render evidence, not adopted

The base is cca4deefa219392ba9c75681fb4ea1a5775775ee. Experimental branch
codex/bloom-mask-candidate is e4acf523afa8e272bf04746d4c6c7ec4b14457e6.
Only bloom_field.gd and three new regression tests/their engine-generated UID differ.
The branch has not been merged into main. This archive makes no speedup claim.

The candidate records the last actual RF mask writes in a separate float32 array.
It skips unchanged Image writes/uploads while retaining the existing growth, decay,
clock, signal, redraw and dynamic lighting/sway paths. Pending upload survives the
existing null-texture guard. Reset clears independent cache storage. Public direct
growth edits and same-size growth-array replacement remain supported.

Both snapshots passed 106 root tests. Candidate lint/import, 95-scene validation
and main-scene 300-frame run passed with no diagnostics. The full-scene fuzz smoke
and actual release-template performance comparison remain pending; no final
optimization or commercial-performance acceptance is implied.

The same fixture rendered 17 states at 1280x720 and 1920x1080 with default ANGLE
Compatibility/Dummy audio in isolated profiles. All 34 pairs match in public state
(progress/freshness/due/growth bytes hashed as hex text, clocks/count/signals),
full RF Image bytes and full-frame RGBA. Tests cover direct edits, future-due tick(0),
whole-array replacement, zero return, delayed polygon waves, expansion/erosion,
partial decay, temporarily missing texture/restoration, resized reset and cave reuse.
Lighting and sway continue while mask values remain unchanged. These are controlled
regressions, not a natural playthrough or reference-art approval.

The old flower-cache fixture did not flush RF after direct growth edits. It was not
used for this mask-upload proof. The new capture explicitly calls tick and asserts
RF bytes equal the public growth float32 bytes at every captured state. Root visually
inspected the dense replacement and restored-texture frames in addition to comparisons.

Identical baseline/candidate artifact bytes are stored once under paired/. Every
original path, raw SHA/length and archive mapping is in original_artifacts.json.
No image is cropped/rescaled/recolored, and no strict design-reference threshold is
changed. The full earlier visual acceptance FAIL remains unrelated to this regression.
The production worktree was not altered by this experiment; simultaneous result UI
changes belong to their separate working line.
