# Result layout evidence — cf90342

The map/equipment layout and display-corner clipping change was accepted as a local
improvement and committed as `cf90342dcda55ac31405d2ec2dac249f8770974b`.
**Whole-screen visual acceptance remains FAIL.** PhotoStatus focus/shadow spacing near
Notice remains tight; the original map ornamental frame, equipment materials and
statistics still differ. This archive does not authorize a release or claim natural play.

## Counts and selection

- Frozen source: `cca4deefa219392ba9c75681fb4ea1a5775775ee`.
- Three candidate stages each have 12 comparisons against the baseline: **36 pairs**.
  These are layout_only, aspect_only and aspect_clipped, each covering two datasets,
  three result states and two resolutions (1280 x 720 / 1672 x 941).
- Separate adjacent-stage checks: layout -> aspect 12, aspect -> clip 12: **24 pairs**.
  They are different comparisons, not 24 additional independent runs.
- Original valid capture set: 72 framebuffer screenshots and 24 PNG exports across
  four stages. This selected archive contains 32 of those framebuffer screenshots
  (all 12 final main images, two final feedback images, six native images from each
  earlier stage), all 24 exports, and all original manifests/audits. It also contains
  five production probe screenshots and two production exports. Selection is explicit;
  omitted repetitive screenshots are not claimed to be archived.
- Final native-reference reports include full difference, overlay, heatmap and coverage
  images for all three states; earlier stages retain all three raw comparison reports.
  All three immutable 1672 x 941 reference PNGs are included byte-for-byte.

`archive_index.json` maps every raw artifact's original repository path to its archived
path, size and SHA256. All 193 copied raw artifacts are unmodified. Old absolute paths
and historical pending statuses inside these files are intentionally preserved; use
this index to locate the archived equivalent. The final status is recorded in
`raw/production_gate/probe_review.json` and `raw/production_gate/commit_record.json`.
Do not interpret the earlier `production_unchanged.json` as a post-backfill claim.

## Evidence entry points

| Evidence | Archived path |
| --- | --- |
| Product files, exact committed bytes | `committed_source/ui/run_end/reference_result/` |
| Product commit and diff | `product_commit.patch` |
| Layout/aspect/clip baseline audits | `raw/{layout_only,aspect_only,aspect_clipped}_audit.json` |
| Independent stage separation | `raw/phase_separation.json` |
| Complete final candidate screenshots/exports | `raw/aspect_clipped/` |
| Original strict references | `references/` |
| Final strict full-image comparisons | `raw/compare_aspect_clipped_{victory,save_failed,revive}/` |
| Production checks and both probe attempts | `raw/production_gate/` |
| Actual production screenshots | `raw/production_gate/probe/` |
| Actual controller-written PNG files | `production_exports/` |
| Boundary, data and file-byte proof | `raw/production_gate/{probe_review,byte_evidence}.json` |
| Historical failed center test | `raw/validation/tests_old_center.log` |
| Initial failed 1672 mouse-coordinate capture | `raw/baseline/capture.log` |

The initial invalid `baseline/` capture is excluded from all 36 accepted comparisons.
Its raw manifest/log remain diagnostic evidence. Production probe's early preload
failure (`probe_failed_preload.log`, `gate_report_failed_probe.json`) also remains.
Only its diagnostic harness was corrected to load the main scene after autoload
registration; the successful retry is `probe.log`. The six preceding successful
checks were not rerun. The final tooltip path check canonicalizes Windows separators;
it still verifies the tooltip resolves to the actual exported file.

## Scope of the proof

Production checks ran at head `eecd2ee75bbedc2ad750225a83ad1709d7dffdaa` with the five
approved result files backfilled; their SHA256 values and the generated shader UID
match the committed snapshots. Lint/import, 95-scene validate, standalone run,
focused input smoke and 10 tests / 158 assertions passed, with zero validation errors
or warnings. The corrected production controller probe passed; no release build or
natural win is claimed by this archive.

The production probe uses a real main controller and a 60-frame seeded run, then
forces the result ending. Save-failed settlement sets the profile read-only. Photo
uses actual mouse input -> static result signal -> NightShell -> controller save ->
SubViewport snapshot -> PNG writer. The long error text image is an injected feedback
fixture after successful PNG writing, not proof of a PNG write failure. Isolated
candidate captures use their documented result fixtures and a capture save handler;
they are distinct from the production controller and any other chat's natural QA.

The complete 4096-cell world remains inside the 776 x 480 viewport. Its projected
rectangle is `[148, 0, 628, 480]`, formerly `[208, 0, 688, 480]` in 896 x 480.
The removed pixels are 60 background-context pixels per side; world scale is unchanged.
All six final isolated exports equal the old central crop in RGBA; display clipping
leaves the encoded PNG file bytes identical to aspect-only. The two actual production
exports share SHA256 `78643bf9d44ad6eb65711d41ecb76ddaf631a992a44e494439f941f7223ea294`.

Statistics bounds/pixels are unchanged. Footer control bounds are unchanged. At 1280,
pixels below y590 are identical. At 1672, victory has 3581 changed footer pixels with
maximum channel delta 2; revive has 33 with delta 1; save-failed has none. The possible
ancestor-transform rasterization explanation was not independently proven. These
differences remain disclosed, not hidden by tolerances.

Full-reference comparisons use native images, zero exclusions, no registration or
recoloring, and unchanged thresholds. Final MAE: victory 29.70660, save-failed 30.60894,
revive 30.59016. Every strict gate remains **FAIL**; these numbers are not completion
percentages. Run `python verify_archive.py` in this directory for working-file
integrity checks, or `python verify_archive.py HEAD` to also verify Git blob bytes.
The local `.gitattributes` disables newline normalization for raw evidence, committed
source snapshots and the original patch so that future checkouts retain exact bytes.

No rejected statistics art, disconnected frame sample resources, shader caches or
editor settings are included. Candidate source is evidence under `docs/.gdignore`,
not an extra imported game resource. Next MapFrame work is a separate offline candidate.
