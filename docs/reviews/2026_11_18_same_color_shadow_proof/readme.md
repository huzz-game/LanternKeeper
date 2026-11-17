# Same-factor enemy shadow ordering: independent GPU pixel proof

2026-11-18, Asia/Shanghai. **Diagnostic only: no production merge and no performance samples for this revision.** The second measured candidate and its frozen files remain unchanged; its 5.40% result must not be assigned to this variant.

After the corrected candidate fell back on 51.77% of observed frames, the coordinator proposed testing whether near-equal enemy-Y ordering remains visually identical when the shadows have identical color/alpha factors. This experiment uses actual local Compatibility/ANGLE GPU rendering and full RGBA pixel comparisons. It does not accept a mathematical commutativity argument as proof.

Round17 passes59 pairs. Round18 adds explicit same-color near-Hero/Trail coverage and passes **60/60 pairs**, all pixels equal in all RGBA channels. Strict runtime diagnostics are clean; lint and validation have zero errors and warnings. Renderer, driver, engine build, feature flags and viewport metadata are retained in each fixture report. Captures are1280x720, transparent, noHDR/noMSAA, fixed60FPS for visual comparison only, not timing.

## Narrow rule being tested

The measured candidate falls back for any unequal near-Y enemy pair. This diagnostic retains that fallback only when adjacent near-Y enemies differ in one of shadow.color, shadow.modulate, shadow.self_modulate or actor.modulate. It requires the factors themselves to match, a stronger condition than matching only their final product. Near-Hero/Trail fallback is unchanged, because those differently rendered items must retain their original interleaving. Original polygon/no-AA/no-texture/no-material scene assumptions remain in the checked component contract.

Static inspection of the current production ShadowEnemy scene shows fixed shadow color(0.025,0.02,0.07,0.5), with default white shadow/root modulation. Production ShadowEnemy code changes sprite.modulate; searches of gameplay/core/component code did not find enemy-root or shadow modulation/color writes. This is source evidence for the current assets, not a blanket promise about future effects or arbitrary scene inheritance. The GPU cases use real pooled enemy scenes of four types and their varying shadow scales.

## Added cases

The original42 boundary/lifecycle pairs remain in the suite. The18 additions are:

- Nine same-color near-Y cases: origins -100,0,+100, three cyclic assignments of increasing Y to pool order; batching is asserted to remain active with3 instances.
- One dense180-enemy near-Y chain with varying X and actual type-dependent sizes; all180 stay batched and the raw RGBA output matches the original polygons.
- One same-color near-Hero/Trail case; runtime reason must be near_anchor, all batches empty, original shadows restored.
- Six deliberately different-factor cases: base color, base alpha, shadow modulation, shadow self-modulation, actor modulation, and equal final product with different factors. Each asserts near_enemy fallback and zero batch instances, and then compares the restored original rendering.
- One common0.8 modulation case, also compared on the GPU with zero pixel difference.

The differently colored near-Y failures from earlier attempts are still retained in ../2026_11_18_shadow_batch_boundaries; this archive does not replace them. The final fixture retains prior exact/near ties, alpha order, transforms, pool reuse, scene independence, hiding/disabling/detachment/free cleanup, and fallback recovery.

## Scope and remaining gates

Exact fixture source, all raw PNGs/logs/comparison reports, validation logs, and the small component diff are included. The base source remains the earlier isolated shared-material rendering fixture, identified by source_manifest.json; it is not a new production-source freeze and no old AI should be transplanted from it.

This establishes pixel agreement for the listed tested states on the local renderer. It does not prove all possible colors, modulation values, lighting modes, renderers or transformations. Before adoption, integrate only the component delta into a current production candidate, preserve AI/pool/lifecycle, rerun its full correctness checks, and measure a new frozen candidate in an exclusive window with fallback counters and180 total shadow coverage.

A shared-material-only candidate is still a separate option. No same-current-baseline three-run comparison of that simpler option was performed here, and the new batching variant is not declared preferable without measurements.
