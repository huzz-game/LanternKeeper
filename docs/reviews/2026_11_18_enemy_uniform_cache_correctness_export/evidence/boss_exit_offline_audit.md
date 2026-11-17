# Baseline Boss test exit-resource audit — offline only

Follow-up status: the subsequent authorized engine window confirmed the exact leak as
`AudioStreamWAV` / `AudioStreamPlaybackWAV` for `res://assets/audio/sfx/boss_alert.wav`.
See `runs/baseline_boss_verbose_buffered/stdout.log`. Two prior verbose runs that wrote
directly to disk exited cleanly; they were retained and did not erase the prior failure.
Buffering the complete verbose output before archiving, as in the existing Python test
wrapper, reproduced the leak without filtering any log content. Both verification
runners now await the existing audio shutdown once after all tests/cleanup. Both Boss
suites pass 7/7 with `drained=true` and no exit errors/warnings. Original runner, corrected
runner, diff and SHA256 are preserved in `runner_shutdown_fix/`. The original offline
reasoning below is retained as history; final results are in `correctness_result.json`.

Date: 2026-11-18. No engine was launched for this audit. MapFrame owns the current window; cave 1/2 is scheduled before the next uniform correctness window.

## Established evidence

- `runs/baseline_test_boss_casts/engine.log`: all seven assertions groups passed, no SCRIPT ERROR, mini runner reported zero orphan nodes, but engine exit reported two ObjectDB instances and one resource still in use. The outer correctness gate correctly returned failure. No log filtering or pass override is allowed.
- `tests/test_boss_casts.gd::_world()` uses `add_scene`, so every world, including earlier worlds whose local variables are reassigned, is registered with the test framework for cleanup. Tests do not manually detach scene nodes. The pause test restores tree.paused=false before it finishes.
- `tests/test_case.gd::_mini_cleanup()` releases recorded input, queue_frees registered Nodes, clears the autofree array and awaits a process frame. The mini runner invokes this after each test, invokes script cleanup, queue_frees the test root, then awaits two frames before checking orphan nodes. Thus there is an existing deferred-node cleanup path, and observed orphan count was zero; this does not prove all RefCounted/audio resources are released.
- `mini_test_runner.gd::_finish()` prints the result marker then calls `quit()` immediately. There is no project-audio shutdown/drain call at the runner's end.
- `test_boss_death_during_windup_cancels_effect_and_preserves_victory()` sets dawn=0.8 and invokes actual `world._tick_spawning(0.0)` before killing the boss.
- `game/night/night_world.gd::_tick_spawning()` invokes `AudioManager.play_sfx(&"boss_alert", 0.0)` when it creates that boss.
- The frozen `assets/audio/sfx/boss_alert.wav` is 0.85 seconds, mono, 44100 Hz (read with Python wave; no engine). The death test and subsequent final test report about 51 ms and 52 ms respectively. Explicit simulated delta calls do not necessarily advance the audio mixing clock by those simulated amounts.
- `autoloads/audio_manager.gd::play_sfx()` calls player.play() even in headless mode. Only BGM startup/playback is guarded by DisplayServer=headless.
- AudioManager `_exit_tree()` stops players as best effort; its public async `shutdown()` explicitly stops/clears streams and waits for a real audio mix plus a subsequent main-thread update with a bounded grace period. It is intended to precede SceneTree.quit().

## Leading hypothesis, not yet confirmed

The real boss-spawn SFX can still hold an AudioStreamPlaybackWAV/AudioStreamWAV reference when the generic mini runner exits. This is consistent with the two-instance/one-resource count and the lack of a runner shutdown wait. The earlier *graphical capture* leak was independently identified by verbose logs as sanctuary_theme.wav and eliminated by calling the existing shutdown method, but that does NOT identify the Boss suite's leaked resource. Its present log does not name the resource.

No evidence currently attributes the failure to the candidate's uniform cache. It occurred in the pinned baseline. Do not label the candidate correct overall until the exit gate and remaining regressions pass.

Other possibilities remain open until verbose identifies the objects: a test-owned RefCounted/session/resource reference, pool/animation resource retention, or an engine resource lifecycle issue. Zero orphan nodes narrows Node lifetime concerns but does not rule out these resource categories.

## Next authorized engine window: minimal discriminating steps

1. Re-run the exact pinned baseline Boss suite with verbose enabled, unchanged tests and assertions. Preserve raw merged UTF-8 logs, leaked class names/resource paths, exit code and mini-test result. Do not merely wait longer or suppress output to turn the gate green.
2. If the leaked objects are the real SFX playback/resource, prepare an identical project-aware *verification runner* on both sides that awaits AudioManager.shutdown() once after all tests and their node cleanup, before final quit. Keep the original runner/tests and failed evidence intact. Record the shutdown result; timeout, false drain, SCRIPT ERROR or exit leak remains failure. Do not stop/disable audio before tests, shut the service down between tests, alter the Boss scenario, or change production AudioManager/gameplay.
3. Re-run baseline Boss first and require a clean exit. Only then run candidate Boss and remaining world-obstacle/night-polish/full-capacity checks. If verbose points elsewhere, stop and inspect that specific lifetime instead of applying the audio hypothesis blindly.
4. The placement-failure fourth focused test remains an uninstalled/unexecuted draft and is not counted among the three passing focused tests.

No fix has been applied to production, the Boss tests, or the mini runner as part of this audit. No new timing/performance run is authorized or executed. The gate remains FAILED/INCOMPLETE pending confirmation and a clean rerun.
