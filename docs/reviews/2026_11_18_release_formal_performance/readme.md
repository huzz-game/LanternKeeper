# Original release EXE — six formal rendered samples

The original Windows release package completed six formal runs, each in a new user directory, in the authorized order normal/stress, stress/normal, normal/stress. All process, diagnostic, package-integrity, nonce, release-identity, population and raw-sample gates passed. These results do **not** establish stable 60 FPS: normal P99 exceeds the 16.67 ms frame budget, and the 180-enemy fixture has substantial long-frame tails. No long progression chain was started.

## Frozen provenance and protocol

- Production commit: `cca4deefa219392ba9c75681fb4ea1a5775775ee`.
- Probe/tool commit: `eb0f45c`; same probe used for every run, with no changes or retries within this series.
- Original Windows ZIP SHA-256: `226ba45a5cf571030cbcfc37f24910eadfb22790a0cb819df4cf64d02cf84606`.
- Actual EXE SHA-256: `455e0b9e4ba403210391c4ecd8d0c931492901c98f6cf9a14175ffae63a6e894`.
- Probe SHA-256: `dd12a47501d4cc8385e055578a8695e67d92bda595f530b98ba7b838593bc25d`.
- Seed 1117 and the existing movement/upgrade/skill policy; 10 seconds warmup, 20 seconds observation, 60 seconds external cap per process. Six unique nonces and independent fresh profiles. Process times include startup/shutdown and remained below 60 seconds.
- Actual release metadata: Godot 4.7.2 `ed1daf0bf`, `debug_build=false`, `editor_feature=false`, Compatibility / `opengl3_angle`, Intel UHD 630 via ANGLE D3D11, 1280x720, Dummy audio, VSync disabled, max FPS 0. The exact CPU/driver/runtime metadata is preserved in each report.
- The whole original EXE (including embedded PCK), every delivery ZIP member and dependency DLL, the exact one-setting `override.cfg` and the external probe/source files passed pre/post hash checks. Actual raw/effective ProjectSettings are observations; no independent full-default baseline or provenance proof for every loaded resource is claimed.
- The ordinary case samples early normal gameplay. The 180-enemy stress case is a disclosed artificial fixture: high enemy HP, four rank-5 awakened arts and wicks, player invulnerability and ordinary spawns suppressed. It is not natural gameplay evidence or an end-to-end full-run/mobile test.

Pilots and the earlier warning-rejected pilot are excluded from all statistics here. The 5-second pilots live in separate archives. This is not a cache A/B experiment, and comparing these release results directly with prior editor-binary measurements would mix build/runtime conditions.

## Every formal run

All times below are milliseconds. Per-run percentiles use nearest rank over that run's actual monotonic main-thread frame intervals.

| Run | Case | Frames | Mean | P95 | P99 | Max | Frames >16.67 ms | Process seconds |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 01 | Normal | 2625 | 7.620019 | 15.227 | 17.770 | 26.128 | 2.019% | 44.844 |
| 02 | Stress 180 | 1344 | 14.890170 | 26.766 | 32.459 | 48.767 | 21.577% | 44.743 |
| 03 | Stress 180 | 1336 | 14.978198 | 26.539 | 32.330 | 47.692 | 22.605% | 45.020 |
| 04 | Normal | 2610 | 7.663598 | 15.289 | 17.585 | 24.266 | 1.916% | 48.985 |
| 05 | Normal | 2632 | 7.601697 | 15.291 | 17.502 | 24.370 | 1.900% | 45.463 |
| 06 | Stress 180 | 1318 | 15.182310 | 26.832 | 32.739 | 52.288 | 23.141% | 44.805 |

## Across the three repeats of each workload

These are **arithmetic means of the three per-run statistics**, with their per-run minimum–maximum range. In particular, the displayed mean P95/P99 is **not a percentile of pooled frames**. Normal and stress are never pooled.

| Case | Statistic | Mean of run statistics (ms) | Per-run range (ms) |
|---|---|---:|---:|
| Normal | MEAN | 7.628438 | 7.601697–7.663598 |
| Normal | P95 | 15.269000 | 15.227000–15.291000 |
| Normal | P99 | 17.619000 | 17.502000–17.770000 |
| Stress 180 | MEAN | 15.016893 | 14.890170–15.182310 |
| Stress 180 | P95 | 26.712333 | 26.539000–26.832000 |
| Stress 180 | P99 | 32.509333 | 32.330000–32.739000 |

Against 16.67 ms: normal mean and P95 are below the budget, but P99 is 17.502–17.770 ms and about 1.900–2.019% of frames exceed it. Stress mean is below budget, but P95 is 26.539–26.832 ms, P99 is 32.330–32.739 ms, and 21.577–23.141% of frames exceed the budget. Worst observed stress frames span 47.692–52.288 ms. Reporting average FPS alone would conceal these tails; this is not a stable-60-FPS pass.

## Probe and input overhead, render CPU and GPU counters

The original field `probe_and_input_overhead_ms` measures elapsed time from the sampling timestamp through bookkeeping, occasional 4 Hz population snapshots, and `_drive()`. The latter includes the input policy and may synchronously trigger real gameplay actions such as upgrade selection, active skills or ultimate skills. Therefore this is combined probe-and-input/game-action time, not pure observation or instrumentation overhead. In particular, the stress single-frame peaks of 16.431–16.852 ms must not be attributed solely to the observer. The measurement is also not isolated CPU busy time and can include scheduling delays. All original raw values and statistics remain unchanged, and none of this time is subtracted from measured frame intervals. Render CPU is the engine viewport timing counter, not total script/physics CPU or an exclusive decomposition of the wall frame.

| Run | Probe + input mean ms | Probe + input P95 ms | Probe + input max ms | Render CPU mean ms | Render CPU P95 ms | GPU validity |
|---|---:|---:|---:|---:|---:|---|
| 01 | 0.030772 | 0.051 | 0.655 | 2.862841 | 5.297 | zero_only_unavailable |
| 02 | 0.076423 | 0.193 | 16.852 | 7.507812 | 12.765 | zero_only_unavailable |
| 03 | 0.076019 | 0.196 | 16.431 | 7.516668 | 12.622 | invalid_unavailable |
| 04 | 0.030878 | 0.048 | 0.784 | 2.868905 | 5.333 | zero_only_unavailable |
| 05 | 0.031050 | 0.051 | 0.603 | 2.890653 | 5.218 | invalid_unavailable |
| 06 | 0.077203 | 0.199 | 16.490 | 7.581571 | 12.695 | invalid_unavailable |

- Normal `probe_and_input_overhead_ms` run means range 0.030772–0.031050 ms (mean 0.030900); render CPU run means range 2.862841–2.890653 ms (mean 2.874133).
- Stress `probe_and_input_overhead_ms` run means range 0.076019–0.077203 ms (mean 0.076548); render CPU run means range 7.507812–7.581571 ms (mean 7.535350).

Render CPU counters were available in all six runs. GPU timing is **unavailable for analysis in all six**: runs 01/02/04 are zero-only; runs 03/05/06 contain impossible values. A reported single GPU frame exceeds that run's complete process wall time, so its **entire GPU sequence** is invalidated without selecting seemingly normal points. Original raw data and the probe's erroneous `available=true` metadata remain unchanged; the corrected validity decision is a separate analysis layer.

| Invalid GPU run | Original reported mean ms | Original reported max ms | Full process wall time ms |
|---|---:|---:|---:|
| 03 | 17782161.362275 | 53386444.0 | 45020.0 |
| 05 | 6153586403695.269531 | 18446741929984.0 | 45463.0 |
| 06 | 6158245350485.459961 | 18446744027136.0 | 44805.0 |

The series paused after run 03 to disclose this anomaly. The coordinator authorized continuation of the existing sequence with unchanged tools/raw data, treating only the GPU counter as invalid and preserving wall-frame/CPU evidence independently. The hold state and resolution are retained. Runs 04–06 resumed in order; no prior run was discarded or rerun. These counters cannot establish whether the workload is GPU-bound or CPU-bound.

## Acceptance evidence and limits

Every stress initialization and all 234 stress population rows preserve 180 active enemies, 184 resident nodes, and the full active index sequence 183 down to 4, first pool index 0 / first active index 183. Normal initially empty active lists are recorded safely. Each run has distinct start/result/normal-shutdown nonce markers, complete raw series, actual release identity, no engine errors/warnings, a fresh isolated profile and unchanged package/config/probe bytes. Save files are archived per run.

All six actual 1280x720 screenshots passed PNG CRC/scanline checks and visual inspection of gameplay or the disclosed fixture. They are not approved-reference visual comparisons, and visual acceptance remains unresolved. Sampling intervals include engine/scripts/physics/render-driver waiting; they are not isolated CPU busy measurements. Three 20-second repeats on this Windows machine do not prove other hardware, mobile release performance, later-game workloads or a full ten-depth chain.

`summary.json` retains per-run and grouped analysis plus every GPU validity decision. Per-run folders preserve raw report JSON, complete stdout/stderr and file logs, request/argv, exact external scene/script/config, final isolated save and actual PNG. Both log channels retain duplicate marker events independently; never concatenate them for nonce counting. `frozen_tools/` preserves the executed helper/probe versions; `run_next.py` is the orchestration used. The manifest covers exact archived bytes with Git text conversion disabled. No game production file was changed. All engine processes exited; the exclusive window was released before report archiving.

The derived `observer_*` keys in `summary.json` are legacy shorthand for the original `probe_and_input_overhead_ms` statistics with the complete combined meaning above. They do not denote pure observer cost; no raw field or numeric summary was recomputed for this terminology clarification.
