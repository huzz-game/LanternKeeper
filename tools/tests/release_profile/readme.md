# External release probe — offline preparation

Status: **offline draft only**. Python checks and targeted static lint pass. No engine has parsed or instantiated this new Node scene, no release package has been probed, and no performance result exists. The next assigned window must run engine parsing, `inspect_scene` (one root `ReleaseProfile`, attached script, no connections), and normal/stress pilots. The generated script UID can be retained after that first controlled import; none is invented here.

The preauthored scene and copied sampler live under ignored/excluded `tools/`; they do not change the production entry or enter the delivery PCK. `prepare_probe.py` never invokes any executable. It copies an already extracted delivery package into a new disjoint workspace, verifies all bytes, adds only `override.cfg` beside its EXE, and places the external scene/script in a separate directory. The full scene is preauthored; preparation changes only its script reference to an absolute path. Original package files remain untouched.

```powershell
python -X utf8 -m unittest discover -s tools/tests/release_profile -p 'test_*.py' -v
python -X utf8 .agents/skills/godot/scripts/debug/lint_project.py . --path tools/tests/release_profile --pretty

# Only prepares files; starts no engine. Real integrity inputs are required.
python -X utf8 tools/tests/release_profile/prepare_probe.py --package <extracted-release-folder> --exe <relative-exe-path> --workspace <new-absolute-directory> --contract <integrity.json> --case normal_new_game
```

Use a different new workspace and fresh user root for every case/sample. CLI preparation currently exposes pilots only: **2 seconds warmup + 5 seconds sampling, 30 seconds total external cap**. The Python function can prepare the approved later formal protocol, **10 + 20 seconds, 60 seconds cap**, but nothing launches it. Pilots never enter formal aggregates. Require at least 120 real frames; a genuine short-pilot failure is retained, with no repeated workaround attempts.

The acceptance protocol is **original package bytes identical, with one reviewed override setting** (`original_package_bytes_single_override_v1`). It does not require reconstructing engine defaults or extracting individual embedded PCK entries.

Before preparing a real request, supply the integrity contract:

- `protocol`: `original_package_bytes_single_override_v1`; `source_commit`: full frozen Git revision; `exe_sha256`: original EXE SHA-256.
- `delivery_zip`: absolute original delivery ZIP path; `zip_sha256`: its independently recorded SHA-256; `zip_prefix`: member prefix to strip, normally `LanternKeeper/`. The helper hashes ZIP members directly and requires the extracted package to match exactly. ZIP, original/copied EXE and every DLL are checked before and after. All other package members are also compared. No PCK extraction is involved: the entire embedded PCK is covered by the EXE hash.
- `stress_pool`: frozen expected object with `resident_enemies`, `active_indices`, `first_pool_index`, and `first_active_index`. Confirm it from final source and preflight; do not adopt an observed sequence merely to make a failed result pass.
- Optional `runtime_resource_sha256` plus `resource_provenance`: independently sourced exported-entry hashes for supplementary checks. If supplied, they must match; absence is explicitly recorded and does not block the pilot. No completeness claim is inferred.

The isolated copied package may contain only EXE/DLL files, the exact ZIP's `README.txt` / `ASSET_SOURCES.md`, and `.txt` / `.md` / `.json` license documentation under `licenses/`. Loose production scripts, scenes, assets, sidecar PCKs, projects and unknown extra files are rejected. Any future package layout exception needs an explicit reviewed adjustment rather than a broad bypass.

`override.cfg` is byte-checked against the complete expected text: an `[application]` section containing only `run/main_scene` with the external absolute scene path. This remains mandatory even if someone recomputes a package manifest. The original two probe source-file SHAs, their emitted external-file SHAs and the scene script-path substitution are recorded; later changes fail validation.

The probe records actual full raw/effective ProjectSettings snapshots, and validation checks the intended main scene and absence of a later custom settings override. These snapshots are **observations, not an independent baseline**. The result explicitly states that all engine defaults and the provenance of every loaded resource were not independently checked. It does not emit a synthetic settings diff or claim that all defaults were verified. The evidence establishes original package byte identity and the reviewed override text, with the following runtime checks.

The separate authorized runner must call `verify_prepared_files(request)` immediately before launch (also called during preparation and post-run validation), then use `request.json`'s structured argv, cwd and unchanged timeout; call the existing `isolated_environment` helper with its dedicated `user_root`; keep complete logs, elapsed wall time and exit code. It must not add `--path`, `--script`, `--main-pack`, fixed-FPS or headless flags. The request does not itself set process environment or enforce a timeout because it does not execute. Never launch it as an unbounded shell string. Preserve the EXE-adjacent DLLs and original embedded PCK.

The Node sampler preserves the original movement, upgrade and stress-fixture policy. It late-loads the real game after real autoload registration, collects actual frame intervals and renderer counters, saves a real screenshot, and invokes the production `_request_quit` path. Hash checks and settings capture occur outside the timed sample. Pool checks run at 4 Hz, handle an empty normal-play active list, and disclose observer cost. Stress is an explicit fixture, never natural-play evidence.

`validate_evidence` requires unique matching start/result/shutdown nonces, actual release metadata, unchanged source identity, complete package byte identity, any supplied supplemental runtime hashes, fresh isolated save, all expected autoloads, complete raw series, actual rendering, exact requested durations and the stress pool contract. It verifies the exact single-setting override, unchanged delivery ZIP/original/copied package and probe files, and screenshot PNG dimensions. Raw/effective settings are retained without a claim of an independently verified full default baseline. Its screenshot check is only header validation; actual engine screenshot review and full image decode remain required. Its external exit/time arguments must come from the bounded runner, never assumed constants. A valid result still returns `visual_review_pending=true`.

If external settings or resources fail to load, stop and retain the failed evidence. The fallback is the separately disclosed diagnostic release export, with the approved three-file source difference and production SHA checks; this implementation does not silently select that fallback. Neither harness is a player delivery package, and the unchanged player ZIP still needs its normal startup/render/WM_CLOSE gate.
