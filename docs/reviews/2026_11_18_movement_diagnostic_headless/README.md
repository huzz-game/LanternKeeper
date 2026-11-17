# Frozen movement diagnostic entry evidence

This archive covers **only** the diagnostic projects based on
`a8857ac897db20b95ee9377b074e51b1d50cb4ab`. It does not cover subsequently integrated
Boss warning/timer behavior, Photo UI changes, camera changes, or the current
production HEAD. The reference to later commit `f73529f` supplies only the verified
metadata templates for 16 existing MapFrame PNGs; those PNG bytes match the frozen
baseline. It does not advance the diagnostic gameplay source revision.

No graphical behavior fixture or performance measurement has run in these batches.
The successful batch is at **preflight 6/15, measurement 0/9**. These are headless
entry checks, not gameplay equivalence, visual approval, release performance, or
commercial acceptance.

## Preserved outcomes

| Workspace | Observed outcome | Authoritative evidence |
| --- | --- | --- |
| `E:/m2` | Baseline import process exited cleanly; the scheduler rejected unexpected generated PNG `.import` files and fail-stopped before recording a completed stage. | `evidence/m2/state.json`, `r01/process.json`, `r01/process.log`, and exact unexpected import outputs |
| `E:/m3` | All three imports passed. Baseline parse loaded the scripts and scene roots and drained audio, but the scheduler rejected the `Node.name` shadow warning. No continuation of this failed batch. | `evidence/m3/state.json`, `r04/process.log`, `r04/report.json` |
| `E:/m4` | All three imports and all three normal-entry headless parse checks passed, including strict diagnostic logs, source/sidecar integrity, real autoloads, actual engine identity and audio shutdown. | `evidence/m4/state.json`, `r01` through `r06`, and `evidence/offline_and_summary/headless_preflight_summary.json` |

The `m3/r04/report.json` inner report says `ok: true`, but **the stage failed**:
the external log gate detected the warning. A successful inner marker or exit code
does not override the scheduler's failed state. In `m2`, the import process passed
but the post-import integrity gate failed. Both distinctions are intentionally
preserved; no original report has been edited to agree with a later interpretation.

## Corrections and provenance

- `8a2a56a`: initial independent scheduler and controlled behavior driver.
- `69cba1e`: exactly 16 missing PNG import files admitted using verified source PNG
  hashes and complete import metadata hashes, excluding only one generated UID line
  during initial import. Complete bytes are locked afterwards. Added real generated
  UID sidecars for the two tool scripts.
- `025a1d7`: corrected the bootstrap's shadowed iterator; separately pinned console
  launcher and actual engine executable; added approved copying of verified import
  caches into independent new directories.
- `e0c2924`: documented the successful six-stage headless result.

The console launcher SHA-256 is
`c8f0a6bc45a19b33541501e57f6f7cd972ab18453743266339d495cbbe846643`.
It delegates to the sibling engine executable, whose SHA-256 is
`ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424`.
The final reports verify the actual engine's path and hash, while the launcher
remains separately pinned. Runtime identity verification was not removed.

`m4` copied each variant's validated `m3` cache after verifying the old import
evidence, production/instrumentation source hashes and locked sidecars. Only the
explicit bootstrap correction was allowed. Caches are physically separate; the
old failed workspace was not modified. Initial copied-cache hashes are recorded
in `evidence/m4/spec.json`. All three bounded imports still ran.

Final spec SHA-256:
`1b1fe5b32317def538c2a7ca89cba041d7d121287c418529eedae61c761b4284`.
The diagnostic instrumentation/common observer preparation is separately archived
in `docs/reviews/2026_11_18_movement_diagnostic_preparation` (commit `ece16ec`).

## Archive integrity and limits

`manifest.json` lists every copied raw file with its original absolute path, byte
length and SHA-256. The raw evidence uses `-text` Git attributes to prevent newline
conversion. Original workspace state/spec/request/log/report bytes, bootstrap
revisions, per-variant diagnostic helpers and generated sidecars are preserved.
User-data directories, compiled/import caches and unrelated repository documents
are not copied into this archive; their relevant provenance is in the frozen specs.

The offline audit/lint files retain their earlier preparation provenance (`m2`);
they must not be relabeled as a fresh final-runtime result. The headless summary
identifies the final `m4` source and stage results. The successful headless checks
loaded scripts after the project's real autoload initialization and inspected the
two single-node entry scenes. They are not full-project `validate_project` or a
substitute for the pending deterministic movement/pool/damage execution and exact
RGBA comparisons at 1280×720 and 1920×1080.

The nine diagnostics remain frozen as **B,C,T / C,T,B / T,B,C**, and require the
remaining preflight gates plus a separately assigned exclusive measurement window.
No additional samples, production optimization, performance subtraction, or coverage
claim for later Boss/timer behavior is authorized by these records.
