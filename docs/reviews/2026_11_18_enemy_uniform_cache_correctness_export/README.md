# Enemy uniform cache: correctness and clean export evidence

Archived on 2026-11-18 before performance measurement. Correctness passed within
the approved controlled-fixture scope. Both fresh release exports passed. Performance
remains **0 runs**, and no speed improvement or whole-game visual acceptance is claimed.
This commit archives evidence only; it does not adopt the candidate into production.

## Evidence and chronology

- `archive_manifest.json`: SHA-256 and byte length for 320 original files copied from
  `build/enemy_uniform_cache_candidate/`, plus the exact final verification sources.
- `evidence/correctness_result.json`: 38 unique relevant tests passed on each side,
  final lint/validation, 23-state comparison at 1280x720 and 1920x1080, baseline repeats
  and baseline/candidate full RGBA equality; 46 standard visual reports.
- `evidence/runs/`: all original text records from all 42 run directories, including
  unsuccessful captures and the reproduced Boss audio-resource leak. No failed run
  is removed or reclassified as successful.
- `evidence/runner_shutdown_fix/`: original and corrected test runners and their diff.
  The fix awaits existing `AudioManager.shutdown()` after all tests and cleanup, and
  fails if draining fails. It was used only in both verification trees. No production
  audio behavior, test sound invocation, or log filtering was changed.
- `final_verification/`: exact final probe, four-case contract suite and capture driver,
  with UID files. Earlier `evidence/verification/` sources are retained as historical
  inputs; use the final sources when reproducing the final result.
- `evidence/release_bundle/clean_sources_audit.json`: 4,734 pinned source files per side,
  original test runner and BloomField, plus engine/template hashes.
- `evidence/release_bundle/artifacts/{baseline,candidate}/`: original import/export
  logs and stage records, plus artifact manifests. All four processes exited 0 with
  no errors, warnings or timeouts. Each was bounded to 180 seconds.
- `evidence/release_bundle/release_audit.json`: new original-package/ZIP integrity and
  unchanged probe-tool checks. Both packages contain only `LanternKeeper.exe`.
- `evidence/release_bundle/window_release.json`: no remaining engine/game processes
  when the export window was released. The executable was not launched.
- `evidence/release_bundle/profile_pair.py` and `profile_spec.json`: reviewed offline
  controller, fixed B/C,C/B,B/C order, 10-second warmup, 20-second sample, 180 active /
  184 resident entities, 60-second process limit, fail-stop without retries. The spec
  pins the controller itself and unchanged four-tool harness. Full raw GPU values and
  all observation cost remain, with GPU timing explicitly unusable. The actual offline
  `--check-exports` result is `controller_check_exports.json`; no timing state exists.

Historical records are preserved verbatim. In particular `evidence/manifest.json`,
`correctness_archive.md`, `correctness_archive_manifest.json`, and the immutable
`release_bundle/release_manifest.json` describe earlier preparation checkpoints.
Their statements that export was pending are superseded by the later release audit,
not edited away. The earlier archive manifest pins a pre-packaging exporter revision;
the current exporter is pinned by the later `profile_spec.json` and this archive's
manifest. That historical mismatch is expected, not an archive integrity failure.

## Source and release boundaries

Base commit: `cca4deefa219392ba9c75681fb4ea1a5775775ee`.
Only proposed runtime difference: `entities/enemies/shadows/shadow_enemy.gd`.
Candidate SHA-256: `b45d16c2cbf4d50c92af4e5f15acfb9ab6b1d162caab2b4243cbe6ef0dc7c70c`.
The four-hunk patch caches only the final per-instance uniform values; the source
diff, minimum source pair and full base-file inventory are archived.

Clean release trees were reconstructed from Git blobs and only that patch. They retain
the original mini runner, and exclude all verification overlays and the rejected mask
cache. Both performance contracts truthfully name the base commit; the candidate delta
is separately bound by runtime SHA, complete source audit and exported EXE SHA.

No full source tree, `.godot` cache, EXE, DLL, ZIP, user data, or image binary is stored
in this archive. `visual_artifact_index.json` contains 667 image locations and hashes;
images remain at those local paths. Pixel comparison cannot be independently repeated
from this text-only archive without those images or a newly authorized engine capture.
The fixture evidence does not represent natural gameplay or commercial visual approval.

## Verification and reproduction

Run `python -X utf8 docs/reviews/2026_11_18_enemy_uniform_cache_correctness_export/verify_archive.py`
from the repository root to verify every archived original byte without an engine.
Pass `--index` after staging to additionally verify the Git index blobs.

Scripts in `evidence/` are original reproducer snapshots, not relocated executable entry
points: several deliberately resolve repository-relative paths from the original build
directory. For reproduction in a separate checkout containing the pinned commit, copy
the desired script and frozen inputs back to `build/enemy_uniform_cache_candidate/`.
Use fresh output directories; never overwrite the original logs, source trees, exports,
or frozen bundle. Export reconstruction uses `release_bundle/release_export.py prepare`
and separate `export --side ...` invocations. Correctness reconstruction uses
`freeze_projects.py`, then the final verification overlays and corrected runner on BOTH
verification trees. The clean release reconstruction must retain the original runner.

The exact engine commands, arguments, isolated environment locations and outcomes are
in the raw per-run records. Engine reproduction or `profile_pair.py --execute-next`
requires a separately granted exclusive window. This archival work ran no engine.
