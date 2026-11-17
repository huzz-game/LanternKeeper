# Movement diagnostic preparation — offline only

Frozen source: `a8857ac897db20b95ee9377b074e51b1d50cb4ab`. Three independent copies
are under `projects/{baseline,count_only,timed}`, each containing 1,314 original Git
files plus one diagnostic helper. Review/source-pack/cache directories were excluded;
`source_inventory.json` and `excluded_paths.json` record every inclusion/exclusion.
No engine, import, game, calibration or performance run has started.

## Changes and exact reconstruction

- Baseline: original runtime, with the common helper present but no call-site hooks.
- Count-only/timed: identical hooks in `world_mover.gd`, `shadow_enemy.gd`,
  `lantern_hero.gd` and `night_world.gd`. Removing marked diagnostic statements and
  source/actor IDs reconstructs all four original files byte-for-byte.
- `core/utils/movement_diagnostics.gd` is a shared Script resource with preallocated
  integer arrays, not a new node or autoload. Enemy/hero/other counters stay separate.
- Count-only has zero segment timestamp calls. Timed differs only in its mode string
  and the begin/end timestamp operations; hook sites and counter operations are identical.
  The common frame observer still uses its original wall clock in every variant.
- No motion, collision arguments, loop limits, short-circuit branch, return value,
  force-update call order, pool order, animation, flower sway or shader effect is changed.

Review `count_only.patch`, `timed.patch` and `observer.patch`. The separate observer is
derived from the existing release probe but now explicitly requires the pinned editor
executable and a matching diagnostic variant. Its build context and log markers say
diagnostic, not production release. Stress setup, input policy, population snapshots and
input-release methods are byte-identical to the copied original. All three variants use
the same observer. It resets counters after warmup, stops them at the sample boundary,
then snapshots totals outside the timed window. No per-entity output or hot-path array
creation was added to the instrumentation helper.

## Mutually exclusive timing boundaries

These measure elapsed wall duration in CPU code paths, **not CPU busy time**.

| ID | Boundary | Notes |
|---|---|---|
| 0 | Reset blocked/normal; capture origin and remainder | Before first synchronization |
| 1 | First `force_update_transform()` | Before sweep loop |
| 2 | Each original `move_and_collide(...)` call | Native call span only |
| 3 | Null/blocked/normal/remainder response | Ends on both break branches or loop continuation |
| 4 | Compute resolved displacement | After sweep loop |
| 5 | Restore mover global position | Original assignment retained |
| 6 | `force_update_transform()` after restoration | Before return |
| 7 | Enemy's parent-side mover synchronization | After original parent movement expression |
| 8 | Hero's parent-side mover synchronization | After original parent movement expression |

No outer inclusive timer surrounds these spans. Within a synchronous invocation they
do not overlap; loop scaffolding, probe bookkeeping, call/return gaps and parent position
application outside the helper are not a complete partition of CPU time. Timer/function
overhead and scheduling can enter observed spans. Do not sum them and label the result
total enemy CPU, or subtract it from frame/render time. The end timestamp precedes array
accumulation; instrumentation outside spans is still retained in full frame measurements.

Counters: resolve entries, exactly-zero motion entries, native sweep calls, collision
hits, blocked/unblocked resolves and total sweep iterations. Arrays use `id * 3 + actor`.
Segment call counts enable response/native/entry consistency checks without timing.

## effective_radius attribution

Seven production runtime call sites receive explicit IDs, counted only when the
function actually executes: physics setup; shield short-circuit; damage-distance
multiplier; inner-radius multiplier; active ability; orbit drawing; crystal drawing.
`measurement_contract.json` records original source line/expression for each ID.
No result is cached, hoisted or reused. In particular a false shield condition does not
increment that source, and successive damage calls still observe intervening deaths.

The original zero-argument public API remains valid through a default source ID 7.
Direct test/tool callers are grouped as `external_or_untagged`, not assigned a fabricated
runtime origin. The unchanged stress observer makes no such direct call; any nonzero
measured bucket 7 requires retained attribution review before interpreting results.

## Proposed run list, not authorization

`run_plan.json` specifies all pending preflight and a proposed nine-run rotation:
**B/C/T, C/T/B, T/B/C**, three samples per variant. Each would retain seed 1117,
180 active / 184 resident, 1280x720, ANGLE, Dummy audio, 10-second warmup, 20-second sample
and 60-second process limit. Any failed gate stops the batch, with no added samples.
No automatic launcher was created; the behavioral driver, runtime validator and bounded
scheduler still need implementation/review before an assigned engine window.

Compare B versus C for observed counting/hook perturbation and C versus T for additional
timestamp perturbation. These are descriptive differences with scheduling/trajectory
variation, not removable constants or production performance. Raw frames, counts,
wall spans, process logs, nonces, source/engine hashes, screenshot context and GPU raw
values must all remain. GPU timing stays unusable. The completed formal six-run bundle,
spec, four original tools and packages are unchanged; this series is separate.

## Offline verification and limits

`audit_offline.py` passed full manifest checks, four-file reconstruction, counter/timed
source comparison, no-timestamp check, Python AST checks and full project static lint
for all three variants (zero errors/warnings). Original production targets and frozen
formal bundle/tool hashes still match. `api_lookup_offline.txt` was read from the cached
engine API with no executable available to the lookup subprocess.

Engine import/parse, new helper UID generation, external observer scene inspection,
behavioral equivalence and real diagnostic measurements remain unverified. Static lint
is not an engine parser pass. The small new observer scene is a copy of the existing
preauthored probe scene with only its script reference changed; no gameplay scene was edited.
