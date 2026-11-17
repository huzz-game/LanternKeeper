# Release performance entry — offline plan

Status: **plan only; no engine, export, pilot or long chain has been started**. Wait for the coordinator's final frozen commit including the cache, upgrade UI and HUD/result decisions, then an explicit engine window. This plan supplements the archived editor-executable A/B evidence; it does not invalidate that experiment's narrow cache comparison.

## Why external `--script` is not the current route

The official command-line documentation marks `--script`, `--main-loop` and `--check-only` as extended options available only to the editor or templates compiled with path overrides enabled. Absolute filesystem script paths are supported only when that capability exists. [Godot command-line reference](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)

For the exact observed engine revision `ed1daf0bf`, the build defaults disable template path overrides. The main startup code clears script/main-loop overrides without `OVERRIDE_PATH_ENABLED`; a normal scene may run instead, so menu startup or exit code zero is not proof that the requested probe executed. The source also loads real autoloads for a SceneTree startup and resolves the main scene afterward. [Build defaults](https://github.com/godotengine/godot/blob/ed1daf0bf/SConstruct#L271), [startup handling](https://github.com/godotengine/godot/blob/ed1daf0bf/main/main.cpp#L4322)

Read-only inspection of the prior actual exported EXE (`20261118_021737_13432`, SHA-256 `7a87cd68af7bb127c21598f656167ea07fdb38c9484061e9060951fa229a5dc6`) found the disabled-path-override error marker and no script/MainLoop help markers. No executable was launched to test this. This supports the source-based conclusion for that old package; it is not a runtime result for a future package. The inspection record is [binary inspection record](2026_11_18_release_profile_binary_inspection.json).

The preferred short-pilot candidate is the **unchanged actual release EXE with an external test-only `override.cfg` and preauthored diagnostic scene**. A separate diagnostic release export is the fallback. Neither route changes template compilation options or adds a hidden production switch. Neither has been run.

## Preferred route: original EXE plus test configuration

`disable_overrides` defaults to false independently of `disable_path_overrides`. After loading the embedded PCK and project settings, engine startup normally reads `override.cfg` beside the executable, unless settings overrides were disabled. This is a supported settings-loading branch, not the disabled CLI script branch. [Independent build switches](https://github.com/godotengine/godot/blob/ed1daf0bf/SConstruct#L271), [override loading](https://github.com/godotengine/godot/blob/ed1daf0bf/core/config/project_settings.cpp#L747)

Startup accepts an absolute main-scene path. ResourceLoader preserves absolute paths outside the project resource root, and FileAccess routes them to the filesystem. Therefore an external text scene and its external GDScript are a credible entry route without adding tools to the PCK. This is a source-based feasibility conclusion; the actual template's flags, text-script loading and entry behavior must pass a short pilot. [Main scene loading](https://github.com/godotengine/godot/blob/ed1daf0bf/main/main.cpp#L4707), [ResourceLoader paths](https://github.com/godotengine/godot/blob/ed1daf0bf/core/io/resource_loader.cpp#L689), [path localization](https://github.com/godotengine/godot/blob/ed1daf0bf/core/config/project_settings.cpp#L157), [filesystem dispatch](https://github.com/godotengine/godot/blob/ed1daf0bf/core/io/file_access.cpp#L68)

Copy the actual frozen delivery package to a new isolated directory, verify every package member hash, and add only `override.cfg` beside the EXE. Put the diagnostic `.tscn` and `.gd` in a different absolute directory outside the package and source resource roots. The scene's script ext_resource must also use its actual absolute path, with no fabricated UID. No loose `project.godot`, production files, substitute PCK, command-line path override, changed engine flags or system permission changes are involved.

The complete override file has exactly one setting (replace the example with the real absolute forward-slash path):

```ini
[application]
run/main_scene="C:/isolated_probe/release_profile.tscn"
```

The accepted protocol is **original package bytes identical, with one reviewed override setting** (`original_package_bytes_single_override_v1`). Keep the original project main-scene setting and every production byte unchanged. Record and verify the original delivery ZIP hash, compare every ZIP member to the isolated extraction, and recheck ZIP/EXE/all DLLs and every other package file before and after each run. Reject loose production resources, sidecar PCKs, additional project files and unreviewed extras. Record the source SHAs of the external scene/script plus their emitted-file SHAs and the absolute script-reference substitution. Check the entire `override.cfg` text contains exactly the one intended `main_scene` assignment; a recomputed manifest cannot excuse additional settings.

Record actual full raw/effective ProjectSettings snapshots, including feature variants, as observations. Verify the intended main scene and absence of a later custom settings file. Do not treat the observed map as an independent baseline, and do not claim all engine defaults were independently verified. VSync/FPS and other sampling controls remain disclosed under the fixed protocol. Constructing a complete engine-default baseline is not a pilot prerequisite.

The entire embedded PCK is protected by the complete original EXE SHA-256. Individual `res://` exported-entry SHA checks and their source/export mapping are optional supplementary evidence; when supplied, mismatches still fail. They are not a required new PCK extraction project. Results must explicitly preserve the limitation that each loaded resource's provenance was not independently established. Preserve the original package member manifest, external three-file manifest, original probe source hashes, argv, raw/effective settings and logs. This establishes byte identity plus the reviewed single override, not proof of every engine default or runtime resolution decision.

Label results `release_original_exe_external_override`: these measure the original release executable and production resources with an additional diagnostic scene/configuration. They do not represent untouched player startup. `current_scene` is the diagnostic entry; pilot-check that this does not trigger standalone-preview branches or alter the real game's behavior. Use the shared driver, isolation and pilot gates below. If the override is ignored, external resources fail, or invariants differ, preserve failure evidence and stop. Do not try undocumented paths or change security/build settings; use the explicitly disclosed fallback only after a new window is assigned.

## Fallback: isolated diagnostic release export

If the preferred short pilot fails, use a **separate release diagnostic package using the same official release template**. Do not repeatedly try unsupported `--script`, add a hidden production-entry switch, or label this package as the player delivery ZIP.

### Exact permitted project differences for the fallback only

Create a second isolated copy of the same final frozen source used by the real release gate. Before modifications, require identical source manifests. The permitted diagnostic-source changes are:

| Path | Change | Constraint |
|---|---|---|
| `project.godot` | Replace only `application/run/main_scene` with `res://game/diagnostics/release_profile.tscn` | Preserve project name, features, autoloads, input, renderer and every other setting |
| `game/diagnostics/release_profile.tscn` | Add a preauthored Node entry scene attached to the diagnostic driver | Scene-first structure, no construction-time scene generator |
| `game/diagnostics/release_profile.gd` | Add the release driver adapted from the existing rendered sampler | No `class_name`, no production logic edits, no CPU function/block instrumentation |

Every existing production game script, scene, resource and asset must remain SHA-256 identical to the delivery snapshot. Preserve the exact changed-file/setting diff and per-file manifests before import and after export. Generated import metadata is recorded separately using the existing strict helper. `export_presets.cfg` is unchanged: the existing all-resources Steam preset includes the new `game/diagnostics` resources while `tools/*` remains excluded. The player delivery snapshot must contain neither diagnostic file nor its altered main-scene setting.

The source-level SHA gate covers all existing gameplay and assets, not just BloomField. Also retain both export-template hashes, export commands, feature lists, dependency DLL hashes, final ZIP/EXE hashes and the explicit diagnostic label. Keep output packages in distinct directories. A diagnosis-package measurement is release-template evidence with an additional harness, not byte-identical player-ZIP performance.

## Driver adaptation and dependencies

The current sampler has no custom base-script dependency or preloaded game class. It extends SceneTree, defers `_run`, loads `res://game/night/lantern_keeper.tscn` late, instantiates the real app and uses the app's existing methods. It must become a Node attached to the predefined entry scene: `_initialize` becomes `_ready` plus a deferred call; SceneTree root/frame/quit access becomes `get_tree().root`, `get_tree().process_frame` and `get_tree().quit`. Do not manually create replacement autoloads. The real scene is a prebuilt PackedScene instantiated at runtime after the actual exported autoloads exist.

Retain the original warmup/sampling clock, movement/upgrade/skill policy, raw samples, screenshot and normal shutdown through `await _app.call("_request_quit")`, which stops the world, saves the isolated profile and drains AudioManager before exit. Do not use a blind process kill as successful completion. The external process-tree timeout remains a failure path.

Correct the sampler's currently hardcoded editor-only `build_context`. Reports must identify `release_original_exe_external_override` or `release_diagnostic_export`, record `OS.is_debug_build() == false`, `OS.has_feature("editor") == false`, the engine/template identifiers, actual renderer/driver/audio device, resolution, VSync/max-FPS settings, executable path, source/EXE/template hashes, seed and case. Emit a unique `RELEASE_PROFILE_STARTED` marker containing the per-run nonce and case before warmup, and a terminal marker/report with the same nonce. Missing or stale markers/results fail even if the menu appeared or the process exited zero.

Use the existing original sampler's normal/stress cases. Do not blindly copy the stress-only pool observer into the normal case: its active array may be empty. For normal play, safely record empty arrays and `first_active_enemy_pool_index = -1` when appropriate; natural spawning and changing population remain untouched. For stress, preserve the existing disclosed setup (180 enemies, existing arts/wicks, invulnerability, suppressed ordinary spawn timer) and check all 180 active indices, 184 resident nodes and correct pool-vs-active index meanings. The frozen final code must determine the expected pool sequence; do not assume an old contract if the source has changed.

## Isolation and launch

Reuse the existing `isolated_environment` directory structure with a new user root per pilot/sample. Keep `APPDATA`, `LOCALAPPDATA`, XDG data/config/cache and temporary directories inside that run's dedicated workspace. Verify reported `OS.get_user_data_dir()` resolves beneath the expected root. Reject portable-mode marker files. The actual profile must be fresh, and all incidental saves remain in the isolated directory.

Launch the selected actual release EXE by absolute path, with its exported package directory as the working directory and all required ANGLE/D3D DLLs retained. Use the embedded PCK from that EXE. Do not pass `--path`, `--script` or `--main-pack`, and do not place loose production source beside the package. The intended arguments are:

```text
<diagnostic>/LanternKeeper.exe
  --resolution 1280x720 --rendering-method gl_compatibility
  --rendering-driver opengl3_angle --audio-driver Dummy
  --disable-vsync --max-fps 0 --log-file <isolated-run-log>
  -- <one JSON object with nonce, case, seed, durations and output paths>
```

Use structured argument arrays. The external runner records the exact argv, EXE/dependency hashes, environment-root locations and complete stdout/file logs. Explicit `--log-file` is useful for a release GUI executable whose output may otherwise be buffered or unavailable through pipes; confirm supported behavior in the pilot rather than assuming editor-console behavior.

## Export and short-pilot acceptance

1. Receive the final immutable source and successful real delivery release gate. Prepare the preferred original-package copy and its three external test files, verifying the delivery ZIP, every original package member hash and the exact single override. No re-export is needed for this route.
2. With the existing Godot skill and explicit local engine path, lint, inspect the entry scene and parse/validate the adapted driver in an isolated harness project without editing delivery source. All calls are bounded and need an assigned engine window. Only if using the disclosed fallback, import/validate its three permitted source differences and export the **release** configuration using the same official Windows Steam preset. Do not ship or overwrite the real delivery ZIP.
3. In the next exclusive window, run a short actual selected-EXE normal pilot and a short stress pilot (planned 2-second warmup + 5-second observation; 30-second external process cap). These are entry/measurement-integrity checks, not performance results. Require the normal sampler's minimum 120 observed frames rather than treating a menu screenshot as success; insufficient samples fail the pilot instead of being stretched into a benchmark.
4. Each pilot must show the matching start/terminal nonce, true release metadata, real expected autoloads, the actual game's HUD/world, correct case provenance, isolated fresh save, nonzero actual draw calls, real 1280×720 screenshot, valid raw series, correct stress pool contract, no script/error/warning diagnostics, and successful ordinary app shutdown. Recheck all package/source hashes. If any gate fails, stop and preserve evidence; do not start the full samples.
5. Only after pilot approval, measure normal and stress independently three times each, with 10-second warmup, 20-second sampling and 60-second per-process cap in a sole engine window. Retain every raw report/log/screenshot and mean/P95/P99, actual observer cost and renderer timing availability. Do not pool normal with stress, release with editor, or pilots with formal samples. GPU-unavailable values remain unavailable.

Neither the external override/probe files nor the fallback diagnostic package may enter delivery. The real player ZIP still receives its separate unchanged startup/render/WM_CLOSE gate. Diagnostic success does not replace that delivery validation, and any later source changes require a new matched freeze.
