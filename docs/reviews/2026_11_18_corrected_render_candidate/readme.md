# Corrected rendering candidate on current production code

2026-11-18, Asia/Shanghai. **Prepared and correctness-checked only. No performance samples for this revision and no live merge.**

The source is frozen from ff72e8fdcd9a5d5f409fb834922773a882f19745. Required ancestors are AI fix 301fa38, SeededRng fix 51aeefe, gamepad A accept binding d853ea2 and independent per-map bloom-record persistence e585586. The original 1183 committed-file fingerprints are in freeze.json; uncommitted worktree changes were not copied. Later documentation-only commits do not change this frozen runtime source.

Baseline retains independent enemy materials and original Polygon2D shadows. Candidate adds shared instance material and the corrected shadow-batch component from the prior boundary investigation. It retains exact-tie order and falls back to original polygons for unequal near-Y ordering. Disable/hide/detach/free cleanup restores original shadow visibility. Both sides receive identical profiling metadata and the identical actual-main-scene lifecycle helper.

## Verification

- Both sides: import, lint and validate pass; zero errors and warnings. Imports changed no source metadata. Scene trees and connections were inspected.
- Both sides: full root test suite **97/97**, zero failures/errors/non-test failures.
- Each side runs ten actual start_run / _show_menu cycles. All twenty state records retain one world ID and one fixed set of 184 resident enemy IDs. Active count alternates 180 and 0; candidate active states have 180 shadow instances and menu states have zero.
- First and tenth runs are captured at 1280x720 with Compatibility/ANGLE, fixed 60 FPS, Dummy audio, and isolated save paths. Within-source shadow-mode comparisons and cross-source production-baseline versus corrected-candidate comparisons yield **six pairs, all RGBA differences zero**. These are raw full-world frames including HUD, not masked or resized images. Both strict engine logs pass.
- Candidate ShadowEnemy reverses exactly four render-parameter-call replacements to recover baseline bytes. AI, pool, WorldMover, NightWorld logic, RNG and profile-v3 source are byte-identical across sides. New component lines are at most 97 columns (tabs expanded to four), with explicitly typed variables/arguments/returns.
- The profiler received identical additional metadata on both sides; its syntax was checked through headless --check-only. After the common diagnostic helper/probe additions, lints were repeated and final file manifests were written separately from the initial preparation manifests.

The prior **42-pair** near-Y and component-lifecycle proof is preserved in ../2026_11_18_shadow_batch_boundaries. This integration includes that behavior plus formatting and per-process-frame counters. The earlier six timing samples in ../2026_11_18_formal_render_ab measured the older imperfect version and are not performance evidence for this revision.

## Fallback accounting for the next measurement

The component increments processed, batched and fallback counters once in its actual _process callback, with predeclared reasons contract, pool, near_anchor and near_enemy. A direct test call to sync does not increment these frame counters. Hidden/inactive scenes do not contribute to the active-frame counters.

The common 4 Hz probe records cumulative frame counters and an independent copy of the reason counts. It also records current runtime reason, original visible-shadow count, batch instance count, 184 instantiated enemies and first child index 0. The prepared sampler requires original_visible_shadows + shadow_instances == 180 for the candidate. Normal mode must be 180 batched and zero original; near-Y fallback must be zero batched and 180 original. Structural-contract violations remain failures. Baseline requires all 180 original shadows.

The sampler reports counter deltas between the first and last 4 Hz observations, including those observation times. That observed interval excludes the fractional edges of the 20-second sample and is labelled accordingly, rather than claiming exact full-window coverage. This reveals whether the corrected optimization spends much of the run restoring individual draws. sample_only.py is staged but **has not been run**; another coordinator-exclusive window is required.

## Evidence locations

reports_prepare contains both complete import/lint/validate/inspect/root-test records and the initial candidate diff. reports_visual contains both full engine logs, twenty lifecycle records per side, eight raw PNGs and six pixel comparisons. sources holds exact changed files, common helpers, RNG and current profile-v3 code. All other original inputs are recoverable from the commit and freeze.json.

The authoritative current source manifests and final candidate.patch are in **reports_final_prepare_verified**. reports_final_prepare retains an audit-script FileNotFoundError caused by checking core/data/night_profile.gd instead of the actual autoloads/night_profile.gd. Both lints and profiler parses had already passed. The corrected audit validates the actual path and reuses those unchanged successful check logs; the failed script and result remain archived. No engine diagnostic was ignored or filtered.

The final source difference set contains twelve files: shared material/shader/UID, shadow component resources/UIDs, enemy script's four render calls, and the two scene bindings. The common profiler/lifecycle helper are identical on both sides. No global shader capacity setting, active-enemy count, AI, collision or existing shadow geometry was reduced.

Capacity and API limitations remain explicit: normal production restart/menu reuse uses one resident 184-object pool; two full simultaneous pools previously exceeded the tested instance-uniform capacity. Stop this component through enabled=false or process_mode=DISABLED before bare set_process(false). New unrelated z=-1 ordering content or property-only hierarchy/material changes require the component contract to be re-audited.
