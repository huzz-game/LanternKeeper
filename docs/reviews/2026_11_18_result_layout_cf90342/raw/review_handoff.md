# Result layout — local improvement approved, backfilled, not committed

Post-review status: the coordinator inspected the final actual screenshots and authorized
offline backfill of the five validated owned files. This has completed without engine use
or commit; exact SHA values are in production_backfill.json. remaining_gates.md lists
the production checks still awaiting the next explicit short engine window.

Frozen source: cca4deefa219392ba9c75681fb4ea1a5775775ee. Engine used only the isolated
source in source.json, isolated APPDATA/TEMP and a bounded120s wrapper. Engine window
has been released; no further engine work is planned without the coordinator's window.

## Four separate stages

- baseline_verified: unchanged frozen product with two-size capture instrumentation.
- layout_only: dispatcher layout plan only, original896x480 viewport/materials.
- aspect_only: layout plus the independent776x480 viewport/centering change. The name
  means aspect-only delta relative to layout_only, not a baseline without layout.
- aspect_clipped: the one authorized targeted fix for actual rectangular map corners
  covering the frame's rounded gold rim. A display-only alpha clip restores the inner
  rounded edge; viewport exports, source RGB and progress data are unchanged.

Each stage has12 main engine screenshots: two data sets x three states x two sizes
(1280x720,1672x941), plus6 focused PhotoStatus screenshots and6 real exported PNGs.
Total valid evidence:72 framebuffer screenshots and24 exported PNGs. Seed42, short
stationary run plus injected result-state flags; controlled_full is a3400-illuminated
cell comparison fixture. These are controlled UI evidence, not natural victory or
release-package proof. The initial baseline/ directory is diagnostic-only: the capture
tool initially failed to scale1672 mouse coordinates, so three clicks missed. It is
retained but excluded from all accepted A/B pairs; baseline_verified fixes the input
coordinate transform and all six actual clicks/export operations succeed.

## Measured geometry and behavior

At1280: MapFrame=(61,155,604,378), versus baseline(50,163,608,324). Photo=(258,539,236,47),
versus(236,493,236,47). PhotoStatus=(500,542,165,40), real/focusable/scrollable with
unchanged tooltip semantics. First art control122x128 gives visible frame about106x94;
wick control124x126 gives about107x109. Five dots, equipment identities/ranks/icons and
wick badge semantics are unchanged.142 nodes and15 persistent connections inspected;
Photo signal is correctly serialized from the new PhotoRow path.

For every12-pair stage: actual map4096 cells/hash equals the input and baseline, all
equipment identities/ranks/icons/point strings/badges match. World extent remains
480x480: baseline[208,0,688,480] within896x480, candidate[148,0,628,480] within776x480.
Both include the entire64x64 world rectangle. Every state/size successfully routes a
real mouse click through action_requested to the capture handler, view.snapshot and
Image.save_png. This uses the real page snapshot and PNG writer but is an isolated
handler, not a claim that the full production controller/save-profile flow was run.
Layout-only exports equal baseline byte hash. Aspect exports are776x480. Corner-clip
exports equal aspect-only bytes. phase_separation.json records the fixed60px-per-side
viewport reduction comparison separately from the untouched full-reference comparison.

Statistics bounds and pixels are identical. All measured existing Footer control
bounds are identical. At1280, pixels belowy590 are identical. At1672, victory has3581
changed Footer pixels (channel delta at most2), revive33 (at most1), and save-failed0.
These small differences are localized to existing button/text rasterization, consistent
with changed ancestor transform arithmetic; their precise cause was not independently
proven. They are retained, not hidden by tolerance or described as zero visual change.

PhotoStatus ends aty582 while Notice begins586. Focus outline and button shadow leave
very tight visual space; no text overlay is evident in the inspected actual screenshots,
but this remains a visual-review concern, not passed merely because rectangles separate.
The Photo button hit rectangle reachesy586. Existing keyboard/gamepad/mouse/focus tests
pass. No extra layout correction was spent here; the single targeted fix addressed the
clear map-corner overlap. Full artwork frame matching remains incomplete: map frame is
still the existing thin rim, and equipment material differs from the approved reference.
The8 original-image straight-edge resources remain disconnected; contaminated corners,
fake map flowers/icons/numbers have never been inserted into the candidate UI.

## Native full-reference metrics

tools/visual_compare.py used original1672x941 approved images, unchanged hashes, zero
excluded regions, no alignment, recoloring or threshold relaxation. Cropped strips are
review aids only. All three strict visual gates remain FAIL. Lower error is not completion.

| State | Baseline | Layout only | Layout + aspect | Final corner fix |
|---|---|---|---|---|
| victory | 32.54700 | 29.98750 | 29.70502 | 29.70660 |
| save_failed | 33.26065 | 30.86329 | 30.60756 | 30.60894 |
| revive | 33.12054 | 30.82357 | 30.58925 | 30.59016 |

## Validation and delivered files

Isolated lint0 errors/0 warnings; validate95 scenes0 errors/0 warnings. Existing10 tests
passed with158 assertions and0 orphan nodes. One old test initially failed because it
hardcoded light center(448,240); it now verifies the light is at the actual viewport center.
Light radius/authored landmark/source isolation assertions remain. The original failure
is preserved in validation/tests_old_center.log. Capture logs contain no SCRIPT ERROR.
No third size, new image generation, statistics material work, export build or long chain.

candidate_source/ contains the five proposed product/test files; candidate_files.json
lists exact hashes. Capture instrumentation and the disconnected reference-frame sample
assets are excluded from proposed product changes. layout_only/validated_source and
aspect_only/validated_source preserve intermediate resources. production_unchanged.json
verifies all75 owned production files against freeze (CRLF-only checkout differences
explicitly listed) and an empty owned git status at the end of isolated verification.
That pre-backfill record is historical. Subsequent authorized offline backfill is recorded
separately in production_backfill.json; no commit has been made.


## Final production gate and commit — 2026-11-18

Supersedes pending/backfill-only status above. Approved owned files committed as
`cf90342dcda55ac31405d2ec2dac249f8770974b` (five approved files plus engine-generated
shader UID). No shared docs, reference samples, statistical candidates or harness files
were committed. Production lint/import/validate, standalone run, focused smoke and
10 tests / 158 assertions passed. Corrected production probe passed in 9 seconds;
engine window released and no further engine calls made. Original failed harness
preload log is retained. All offline data, bounds, export-path and image checks passed
with existing visual limitations. Evidence: production_gate/probe_review.json,
production_gate/byte_evidence.json and production_gate/commit_record.json.

Actual main-controller exports are 776 x 480; full 4096-cell world preserved. Both
production PNG files share SHA256 78643bf9d44ad6eb65711d41ecb76ddaf631a992a44e494439f941f7223ea294.
These were short seeded runs with forced result endings, not natural-play evidence.
Injected long feedback is a separate diagnostic fixture. Whole-screen strict visual
comparison remains FAIL; PhotoStatus focus/shadow spacing near Notice remains tight.
