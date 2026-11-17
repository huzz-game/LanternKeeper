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

Before preparing a real request, supply an independently verified integrity contract:

- `source_commit`: full immutable Git revision; `exe_sha256`: actual original EXE hash.
- `resource_coverage`: `all_exported_production_entries`; `runtime_resource_sha256`: all production `res://` exported entry paths and their SHA-256 values, including remapped compiled scripts, binary scenes and imported assets. `resource_provenance` identifies the package extraction/mapping artifact and its hashes. This tool verifies supplied mappings but does not yet extract a PCK or prove the asserted inventory is complete; the release gate must establish that coverage.
- `settings` and `effective_settings`: complete maps keyed by ProjectSettings property name, with values serialized by the same `var_to_str` representation the probe uses. Include feature overrides and defaults; `baseline_provenance` identifies how this independent, same-template baseline was established. Do not manufacture a passing baseline from the diagnostic output itself. Resolving this complete baseline is pending; missing comparison evidence prevents acceptance.
- `stress_pool`: frozen expected object with `resident_enemies`, `active_indices`, `first_pool_index`, and `first_active_index`. Confirm it from final source and preflight; never substitute a guessed or freshly observed sequence solely to make the result pass.

The separate authorized runner must use `request.json`'s structured argv, cwd and unchanged timeout; call the existing `isolated_environment` helper with its dedicated `user_root`; keep complete logs, elapsed wall time and exit code. It must not add `--path`, `--script`, `--main-pack`, fixed-FPS or headless flags. The request does not itself set process environment or enforce a timeout because it does not execute. Never launch it as an unbounded shell string. Preserve the EXE-adjacent DLLs and original embedded PCK.

The Node sampler preserves the original movement, upgrade and stress-fixture policy. It late-loads the real game after real autoload registration, collects actual frame intervals and renderer counters, saves a real screenshot, and invokes the production `_request_quit` path. Hash checks and settings capture occur outside the timed sample. Pool checks run at 4 Hz, handle an empty normal-play active list, and disclose observer cost. Stress is an explicit fixture, never natural-play evidence.

`validate_evidence` requires unique matching start/result/shutdown nonces, actual release metadata, unchanged source identity, actual runtime hashes, fresh isolated save, all expected autoloads, complete raw series, actual rendering, exact requested durations and the stress pool contract. It rejects additional raw/effective setting differences beyond `application/run/main_scene`, verifies unchanged original/copied package and probe files, and checks screenshot PNG dimensions. Its screenshot check is only header validation; actual engine screenshot review and full image decode remain required. Its external exit/time arguments must come from the bounded runner, never assumed constants. A valid result still returns `visual_review_pending=true`.

If external settings or resources fail to load, stop and retain the failed evidence. The fallback is the separately disclosed diagnostic release export, with the approved three-file source difference and production SHA checks; this implementation does not silently select that fallback. Neither harness is a player delivery package, and the unchanged player ZIP still needs its normal startup/render/WM_CLOSE gate.
