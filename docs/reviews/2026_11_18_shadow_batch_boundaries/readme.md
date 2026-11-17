# Shadow ordering boundary and lifecycle diagnostics

2026-11-18, Asia/Shanghai. Isolated visual diagnostics only; no production merge or performance samples for the corrected version.

The coordinator identified two review gaps after the six formal performance runs: approximate Y comparisons could change translucent overlap order, and suppressing original shadow visibility required cleanup when the batching component stops. These diagnostics preserve the performance candidate unchanged and investigate a separate fixture.

## Failure and correction

Round 13 adds ten near-equal-Y cases to the existing 27-pair suite. They use three increasing Y positions around -100, 0 and +100, cyclic assignment to pool order, distinct translucent red/green/blue shadows, and Hero/Trail anchors between those Y values. At +/-100 the step is 0.0006; the near-zero triplet uses 0.000006. This exposes two failures in the measured approximate-comparator implementation: 280 differing pixels each, maximum RGB differences [35,23,12], alpha unchanged. The earlier 27 cases still match exactly. Full raw images and amplified differences are retained.

Round 14 tries strict equality and less-than sorting/grouping. It produces six failures rather than two (280 or 328 pixels). Therefore changing to a strict comparator alone is not an accepted fix for the local renderer's original order.

Round 15 uses a strict, transitive ordering for the normal batched branch, but falls back to the original individual Polygon2D shadows when different Y coordinates are near enough to have ambiguous ordering. The check covers adjacent sorted enemies and each enemy against both Hero and Trail. A conservative guard uses abs(a-b) <= max(abs(a),abs(b),1) * 0.00002 for unequal coordinates; exact ties keep the original sibling-order treatment. In fallback, all original visibility layers are restored and all batch instance counts are zero, so the engine renders its own original order. All 37 pairs then match exactly.

Sorting reads actor/hero/trail local positions directly under a checked identity pool/batch transform. This avoids losing tiny coordinate differences in a global-to-local roundtrip. The scene contract also rejects nonwhite pool modulation. This remains a component for the checked NightWorld hierarchy and tested renderer, not a universal substitute for arbitrary CanvasItem ordering. Changes to hierarchy, transforms, lighting, materials or sort boundaries require renewed validation.

## Component lifetime

The corrected export enabled setter restores original layers immediately when set false. NOTIFICATION_DISABLED restores originals when process_mode becomes DISABLED; visibility notification handles hiding; _exit_tree restores originals when detached or freed. Cleanup checks instance validity and clears batch instance counts. The normal sync also rejects a hidden, detached or disabled component.

Round 16 adds five controlled lifecycle pairs: enabled=false, process_mode=DISABLED, hidden, detached/re-attached at the original sibling slot, and queue_free. Each starts with four active batched shadows, checks original visibility_layer=1 after the action, and compares the fallback image to the original rendering. Reversible actions restore batching afterward and assert four instances and a valid contract. All 42 total pairs pass with every RGBA pixel equal, and the strict engine log has no diagnostics. Lint and validation also pass with zero errors and warnings.

Use enabled=false or process_mode=DISABLED when stopping this component. A bare set_process(false) does not emit the tested disabled notification and is not promised to restore suppressed originals; callers must disable the feature first. Whole-scene hiding/freeing and tested component hiding/freeing are covered. This API contract must remain explicit if adopted.

## Evidence and status

Each round retains exact source, complete runtime log, comparison JSON, raw PNG pairs, and amplified differences for failures. reports_round16_lifecycle_fallback/source/batches.gd is the corrected prototype; candidate_fix.patch expresses the change against the exact measured component in ../2026_11_18_formal_render_ab. The fixture source still uses the historical shared-material snapshot because the tests target raster ordering/lifetime rather than enemy AI; no old AI source should be copied into live code.

The six formal performance samples remain attached to the earlier, now known imperfect candidate. They do not measure this fallback/cleanup revision. The corrected implementation has not yet been integrated and rechecked in a fresh production-version candidate, measured again, or approved for live merge. When measuring it, record fallback frequency so any restoration of individual draws remains visible in the evidence. Capacity constraints from the prior archive also remain: two simultaneous 184-enemy worlds exceeded the tested instance-uniform capacity, while normal single-world ten-cycle pool reuse was verified.
