# Verification protocol and completed correctness evidence

Latest status: the authorized correctness scope is complete; see `correctness_result.json`.
Each side passed 38 unique relevant tests and final validation/static lint with zero
errors/warnings. Both resolutions passed 23-state baseline self-repeat and baseline/candidate
exact state/RGBA comparisons; all 46 standard visual reports are pixel-identical. The
confirmed baseline Boss audio-exit issue was fixed only in both verification runners after
all tests, using the existing async shutdown. Failed histories remain preserved. Engine
window released; performance runs remain ZERO and require new explicit scheduling.

The preparation and execution protocol below is retained for reproduction; statements
about pending execution describe the earlier preparation stage. The final JSON is the
current status and distinguishes controlled regression from natural gameplay evidence.

Base: `cca4deefa219392ba9c75681fb4ea1a5775775ee`. These files are outside production under ignored `build/`. Two complete isolated source trees have now been materialized as `baseline_project/` and `candidate_project/`, with matching verification overlays. No Godot binary, import, test runner or capture was launched. See `frozen_projects.json` and `frozen_file_manifest.json` for byte-level provenance.

## Files and future installation

The exact same bytes from `verification/` are installed in BOTH frozen verification projects:

- `tests/support/enemy_uniform_probe.gd`: shared ordered 23-step state/action probe, real world/pool/scene instances, actual uniform readback; no access to `_submitted_*` cache fields.
- `tests/test_enemy_uniform_contract.gd`: existing mini-test framework suite, checks the shared probe's assertions and flushes deferred pool lifecycle between steps.
- `tools/capture_enemy_uniform_contract.gd`: real-render capture driver for the same probe. Outputs 23 PNGs, full-precision state/trace JSON, source/probe/driver hashes, seed, requested and actual resolution, engine and renderer metadata. Never a timing driver.

New `.gd.uid` sidecars are pending the authorized isolated import; none are fabricated. Retain identical generated sidecars when preparing both verification projects. Do not copy these test/capture files into the uninstrumented timing projects. `candidate.patch` remains the sole runtime diff.

The shared probe instantiates the existing NightWorld PackedScene. It disables automatic callbacks throughout this controlled fixture, but leaves process modes intact so it can explicitly exercise the pool's deferred disable/enable protocol. Only prescribed method calls advance enemy/world state. Its test and capture forms use the same source and input order. The existing production reference fixture remains unchanged and should also be captured separately under its established protocol.

## Actual checks

Checks include real uniform values (not cache fields), lit/dark/transition plateaus, exact fixture-style direct reveal assignment, hit decay, live settings switching, actual shared material with separate instance values, lethal-hit no-op tick, release and same-frame LIFO reuse through the world/pool, post-deferred activation, repeated setup, real world witch alpha overrides/recovery, and moving/animating state. Setup contamination deliberately writes nonzero actual instance uniforms while the proposed caches are zero, then calls setup, proving unconditional reset rather than merely observing cache fields.

Settings toggles happen true/false/true at zero delta within one engine process frame; every intermediate readback is recorded. Separate reduced/normal steps allow both final rendered states to be captured. The test allows 1e-6 for analytic float expectations only. Baseline/candidate state equality and full RGBA equality remain exact; this is not a visual tolerance.

Probe settings changes are restored without saving. Full production validation and existing enemy/boss/pool/movement/animator tests remain required. This focused probe does not replace the original fixture, placement-failure, all-enemy, mist-death integration, bat entry, or blink/cast coverage named in plan.md.

## Capture protocol after authorization

Use graphical `gl_compatibility` rendering (not headless screenshots), external bounded timeout, isolated TEMP/TMP/APPDATA/LOCALAPPDATA and a fresh test profile per process. Run the same installed capture script with environment variables:

- `UNIFORM_CAPTURE_DIR`: fresh absolute result directory.
- `UNIFORM_CAPTURE_WIDTH` / `UNIFORM_CAPTURE_HEIGHT`: `1280` / `720`, then `1920` / `1080`.

At each resolution run baseline B1, baseline B2, then candidate C. First compare B1/B2; stop if baseline repetition is not deterministic. Only then compare B1/C. Capture waits flush rendering/deferred changes while simulation remains explicitly stepped; no wall-clock delta determines a captured game state. A missing output or runtime SCRIPT ERROR is a failure even if process exit code is zero. Both resolution suites require every expected step and empty error lists.

Offline comparator (Pillow environment):

```text
python compare_captures.py <B1> <B2> <new_self_compare_dir> --baseline-self-repeat
python compare_captures.py <B1> <C> <new_ab_compare_dir> --self-repeat-report <new_self_compare_dir>/comparison.json
```

The comparator pins left/right runtime hashes to manifest.json, checks matching engine/renderer/probe/driver metadata, compares exact traces and frame states, and counts changed full-frame RGBA pixels. Runtime source hashes intentionally differ and are checked for authenticity rather than equality. Output absolute paths appear only in comparison-report provenance, not behavior data. Snapshot texture paths use their original resource_path; `res://` paths are retained without rewriting. The comparator explicitly rejects any Windows/POSIX absolute path discovered in trace or frame state, rather than normalizing it away. No threshold, mask, crop, alignment or recoloring. It writes raw RGBA/RGB difference images and 50% overlays; these output artifacts do not modify inputs. Also run the repository's `tools/visual_compare.py` unchanged for its standard difference/overlay/regional reports as required by the project gate. Actual runtime images have not been produced yet.

## Timing protocol — separate from correctness captures

Exactly six uninstrumented runs, three pairs: **B/C, C/B, B/C**. Use the coordinator's existing workload, warmup, metric and acceptance definitions. No automatic expansion to 12 runs, no repeated sampling to obtain a pass. Insufficient/unstable benefit can reject the candidate. Correctness capture runs and baseline self-repeat are not performance samples.

## Current offline verification boundary

Completed: full frozen-tree and overlay hash verification, cache-only API signature lookup, Python parsing, GDScript line-width checks, limited static checks, and full-project static lint on both frozen roots (0 errors/0 warnings each). The full linter obeys existing .gdignore rules; the tools capture driver is additionally covered by the limited standalone checks. GDScript engine parser/import checks, actual tests, captures, comparisons and performance measurements are PENDING. Static checks cannot establish gameplay or pixel parity.

Correctness failure stops further validation/performance progression until resolved and rerun. Even if correctness passes, the six timing runs require a separate explicit timing window from the coordinator; this source-copy authorization is not engine or timing authorization.
