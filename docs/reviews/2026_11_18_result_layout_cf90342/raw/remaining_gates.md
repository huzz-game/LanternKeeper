# Remaining gates after coordinator-approved offline backfill

The coordinator inspected final victory1280 and save-failed feedback1672 and accepted
the layout + aspect + display-corner change as a local improvement. It is not full
visual acceptance. The five files in production_backfill.json are copied byte-for-byte
from the isolated validated candidate. No sample atlas, statistics candidate or capture
instrumentation is included. No staging or commit has occurred.

Already completed in isolated cca4dee source: two-size/three-state A/B and actual PNG
exports, input/data/bounds audits,142-node15-connection scene inspection, map inspection,
lint0/0, validate95 scenes0/0,10 tests158 assertions0 orphan nodes. The current production
head is newer than the freeze; equivalent local files do not replace integration checks.

Necessary next short production engine window:

1. Import the added shader/material under the real production project, record any
   engine-generated .gdshader.uid, and verify no script/shader diagnostics. No UID is fabricated.
2. Run production lint, full validate --warnings-as-errors, and the existing focused
   result tests. Preserve the center-relative scenery test and every other landmark assertion.
3. Run the standalone result scene and a small focused input/fuzz smoke; confirm no
   errors/warnings/orphans and that no integration change invalidates the saved static paths.
4. Capture limited actual production result states and the PhotoStatus/Notice boundary;
   verify map/slot/footer bounds and a real PNG export776x480 with complete4096 cells.
   A package/controller save-flow check may be supplied by the coordinator's natural-chain
   QA; the isolated capture handler alone is not a production controller proof.
5. After those checks and coordinator release, stage only exact owned files plus any
   generated shader UID and the final owned handoff note; then make the small Conventional
   Commit. Do not commit before that window or include other chats' files.

Still unresolved visual items: PhotoStatus focus/shadow spacing near Notice; original
map frame thickness/material; equipment/reference material details; statistics; other
pre-existing whole-screen differences. All three strict reference comparisons remain FAIL.
Do not expand the current change to fix those during this gate.

Historical failures remain: initial baseline mouse-coordinate scaling miss at1672;
old hardcoded448,240 center test;1672 footer raster differences(max2/1 channels).
Strict original-reference comparisons and their unmodified reports remain in this folder.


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
