# Real upgrade effect badges

2026-11-18. See `docs/production/upgrade_effects.md` for the implementation contract.
The final UI displays actual model-derived before/after values and same-source
recipe icons. No damage, cooldown, XP coefficient or choice rule was rebalanced.

`final_icon` contains the final two-resolution, three-state captures and isolated
test evidence: five rule tests/188 assertions and three UI tests/40 assertions.
`verified_021146` contains the full 102-test pass before the additional state test,
validation, main runtime, smoke and inspect reports. The combined 103-test run
belongs to the following frozen release gate. Imports and lint remain clean.

The helper's first untyped dictionary assignment failed after the first capture;
the original timeout log is retained in `final/`. The earlier two-line awakened
badge crossed the cream area; `verified_020903/1280x720/awaken_fixture.png` preserves
that rejected layout. Final ranked cards display one primary metric; the exact
secondary cooldown remains in tooltip/accessibility. Non-ranked lenses/restores
show both metrics, including tradeoffs and caps. The final warm-light icon reuses
the existing hearth asset. All captures are explicit fixtures, not earned runs.

Original-reference comparison uses explicit uniform letterbox, full coverage,
no exclusions or threshold changes: MAE **45.609503**, SSIM **.386198**, mismatch.
The previous rank-only seeded frame measured MAE45.019809/SSIM.388854; this full
image score worsened and is not reported as an acceptance improvement. Different
card identities, world detail, exact layout/material/font differences remain.
The improved information contract is supported by model tests and visual review,
not by pretending the full-image comparison passed.

`raw_manifest.json` hashes all 28 original evidence files. `.gitattributes` keeps
their committed bytes intact. Checks used live shared source and isolated user
data; the next integrated gate must freeze its own complete source snapshot.
