# Clean release comparison source bundle

Status: **both clean release exports completed and verified; engine window released**.
Both roots contain 4,734 pinned files. `clean_sources_audit.json` records full-source,
original runner/BloomField and engine/template verification. No exported executable
has been launched or benchmarked. Both import/export pairs exited 0 without diagnostics
or timeouts. `release_audit.json` records the read-only original-package/ZIP interface
check and unchanged probe hashes. `window_release.json` records the process inventory.
Per-side export results are under `artifacts/`. The original `release_manifest.json`
remains the immutable pre-execution source pin; use these later audits for current status.

## Frozen change

- Base: `cca4deefa219392ba9c75681fb4ea1a5775775ee`.
- Sole runtime difference: `entities/enemies/shadows/shadow_enemy.gd`.
- Baseline SHA256: `80e1dcf6bcc84b1a5d86dd36acb0b70e1925824c40f800a72ee9b05accd58778`.
- Candidate SHA256: `b45d16c2cbf4d50c92af4e5f15acfb9ab6b1d162caab2b4243cbe6ef0dc7c70c`.
- The script's `.gd.uid` is unchanged and accompanies both sources.
- `candidate.patch` is the complete four-hunk runtime diff. No redraw optimization,
  mask cache, profiler counters, timers or diagnostic callbacks are added.

`runtime/` contains the minimal original/candidate source pair. `base_tree_manifest.json`
pins all 4,734 original tracked files by Git blob and SHA256. `release_manifest.json`
pins the delta, original preset, local engine binary and release template. This bundle
materializes against the local Git object database; it is not a standalone exported game.

## Separation from correctness projects

Do **not** export `../baseline_project` or `../candidate_project`: they contain verification
overlays and a project-aware test-runner teardown fix. `prepare` instead reads the exact
pinned Git blobs into two fresh roots, then applies only `candidate.patch` to the candidate.
It never copies either verification project or its `.godot` cache.

Both clean roots retain the original tracked mini runner with SHA256
`489e90aca61f511dc0824204933108c795e5240ede9a83985b287c9a0ea732e9`.
The correctness-only runner has a different hash and is forbidden here by full-tree checks.
The three added verification scripts are explicitly rejected if found. Original tests/tools
from the commit remain original source files and are excluded by the original Windows
export preset. `.agents` is a hidden source directory; its runner is not part of gameplay.

The original `game/bloom/bloom_field.gd` hash is checked on BOTH sides. All tracked files
must match cca4dee except the single allowed candidate script, so the rejected e4acf52
mask-cache changes cannot enter through a copied working tree.

## Reproduction commands and scheduling

Run from the repository root with Python 3.11+:

```powershell
python -X utf8 build/enemy_uniform_cache_candidate/release_bundle/release_export.py plan
python -X utf8 build/enemy_uniform_cache_candidate/release_bundle/release_export.py prepare
python -X utf8 build/enemy_uniform_cache_candidate/release_bundle/release_export.py verify --side baseline
python -X utf8 build/enemy_uniform_cache_candidate/release_bundle/release_export.py verify --side candidate
```

`plan` only reads. `prepare` only creates source files and audits them; it does not execute
Godot and refuses to overwrite an existing clean tree. No linking or shared writable cache
is used. `verify` rejects any changed tracked file or unreviewed addition outside `.godot`.

Only during a separately assigned **export window**:

```powershell
python -X utf8 build/enemy_uniform_cache_candidate/release_bundle/release_export.py export --side baseline
python -X utf8 build/enemy_uniform_cache_candidate/release_bundle/release_export.py export --side candidate
```

Export uses the unchanged `Windows Desktop (Steam)` preset, x86_64 release template,
embedded PCK and the base commit's `steam,pc` features. It does not inject version metadata
or edit the preset/project. Each side has separate TEMP/TMP/APPDATA/LOCALAPPDATA and import
cache. The pinned installed release template is copied into that side's isolated template
directory without copying user configuration or credentials. Engine/template hashes are
checked before use.

Each import/export process is bounded to 180 seconds. Raw merged logs are preserved in
full; any timeout, nonzero exit, SCRIPT ERROR, ERROR or WARNING stops the pipeline. Sources
are verified before and after engine operations. All output EXE/DLL files are inventoried
under `artifacts/{side}/original_package/`; logs remain outside the original package.
`LanternKeeper.zip` contains exactly those bytes under `LanternKeeper/`, verified member
by member. `artifact_manifest.json` records original package, EXE/ZIP/file hashes and
source provenance for `prepare_probe.py`. The EXE is never launched by this script.
Existing output directories are not overwritten.

## Performance remains separate

After export review, the coordinator must assign an explicit timing window and use its
existing unchanged stress workload with these release artifacts. The order remains exactly
**B/C, C/B, B/C** — six runs, three pairs. No automatic increase in samples or retries to seek
a pass. `profile_pair.py` is prepared for review and does not launch by default.
`--plan` validates the frozen spec; `--check-exports` verifies both new original packages
offline. Only `--execute-next` launches a single formal run after a separate explicit
window grant. Failed or interrupted series cannot resume; complete series cannot extend.
The controller preserves raw evidence, GPU-unavailable status and all observation cost.
`profile_spec.json` pins unchanged probe/runner bytes, controller, exporter and source
manifests. Both source-commit fields identify the actual base commit; the candidate's
uncommitted runtime delta is separately recorded by runtime SHA and EXE provenance.
Correctness success makes no speed claim.

## Evidence

`../correctness_result.json` records the approved correctness scope: 38 unique tests per
side, final lint/validation, two resolutions' 23-state repeat/AB state and RGBA equality,
and 46 standard visual reports. `../runner_shutdown_fix/` records the verification-only
audio-drain change. `../correctness_archive_manifest.json` indexes the source boundaries
and retained failure evidence. Historical failures are not removed or counted as passes.
