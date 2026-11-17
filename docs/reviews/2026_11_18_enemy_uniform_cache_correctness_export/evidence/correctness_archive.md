# Uniform cache correctness archive and release boundary

The approved correctness scope passed on 2026-11-18: each side has 38 unique relevant
tests, final static lint and engine validation without errors/warnings; both resolutions
have 23 exact states with baseline self-repeat and baseline/candidate full RGBA/state
equality. The 46 repository-standard visual reports are pixel-identical. This is controlled
engine regression evidence, not a natural-play or whole-game commercial visual signoff.

## Runtime candidate

Exactly one production-intended file changes: `entities/enemies/shadows/shadow_enemy.gd`.
Four diff hunks add two per-enemy float caches, unconditionally reset their corresponding
instance uniforms in setup, and skip only equal final uniform submissions in tick.
Movement, animation, modulate, witch alpha handling, queue_redraw, material resources and
gameplay values are unchanged. The runtime candidate SHA256 remains
`b45d16c2cbf4d50c92af4e5f15acfb9ab6b1d162caab2b4243cbe6ef0dc7c70c`.

## Verification-only additions and changes

- Added shared probe, contract suite and deterministic capture driver under tests/tools.
- The contract grew from the 23-step trace to include real mist death, bat/Boss animation,
  and an impossible-placement geometry fixture followed by pool release/reuse. These are
  test-only inputs, not changed gameplay balance. Final focused count is four per side.
- The capture driver changed from early preload to deferred load so autoload names exist;
  teardown invokes the existing bounded AudioManager.shutdown and clears capture references.
- The generic mini runner was copied identically into both verification projects with one
  project-specific end-of-run shutdown step. Its two finish call sites now await completion.
  The step executes after ALL tests/node cleanup, never between tests or before sound plays.
  A false drain emits an error and fails the result. No log suppression is involved.
- Corrected runner SHA256: `efb4a181863ef28cde7958b95f3728d3dbd78e7fdf6677dd8edc8546201f3412`.
  Original runner SHA256: `489e90aca61f511dc0824204933108c795e5240ede9a83985b287c9a0ea732e9`.

These verification changes are explicitly excluded from the clean release source bundle.
The production checkout was not modified or committed by this work.

## Retained failures and diagnosis

1. `runs/b1_1280`: baseline capture preload ran before autoload globals were registered;
   Settings compile failures were preserved, the owned process was stopped, and the driver
   was fixed on both sides. No candidate pixel conclusion came from that run.
2. `runs/b1_1280_retry`, `b1_1280_clean`, `b1_1280_verbose`: captures produced images but
   failed exit-resource gates. Verbose identified sanctuary_theme.wav playback retention.
   Proper audio shutdown resolved it; only the six clean `*_final` capture runs count.
3. `runs/baseline_test_boss_casts`: seven test cases passed, but the outer gate failed on
   retained exit resources. Remaining suites stopped immediately.
4. `runs/baseline_boss_original_verbose` and `baseline_boss_death_original_verbose`: original
   tests with directly written verbose logs exited cleanly; they did not erase the failure
   or establish its cause.
5. `runs/baseline_boss_verbose_buffered`: preserving complete verbose output in memory before
   archiving, like the normal Python wrapper, reproduced the exact retained objects:
   AudioStreamWAV/AudioStreamPlaybackWAV for `res://assets/audio/sfx/boss_alert.wav`.
6. `runs/baseline_boss_shutdown_verified` and `candidate_boss_shutdown_verified`: unchanged
   seven-case Boss suite, corrected post-suite runner, drained=true, no errors/warnings.
   Remaining suites and the placement case then passed; raw failures remain on disk.

Raw stdout buffering changes output transport only; no lines are removed. The observed
verbose I/O sensitivity explains why the failure needed confirmation rather than being
waived after a clean rerun. None of these diagnostic wall times is performance evidence.

## Next phase

`release_bundle/` contains a pinned minimum source delta, full base-tree inventory, original
export preset and a bounded explicit-action export script. It reconstructs from Git, never
from the verification trees. The rejected mask cache and diagnostic instrumentation cannot
enter its single-file allowlist. Import/export and six-run timing have NOT started; they
require their separately assigned windows. Runtime source is frozen for coordinator review.
