# Crystal depth 8: offline timeout diagnosis

The original chain remains permanently `stopped_technical`: eight attempts, seven verified natural wins. The depth-8 attempt ended at the existing external 150-second deadline; no normal result, settlement, or independent restart exists. Its `victory=false` field does not establish a natural defeat. No engine was started, no retry performed, and no production or frozen helper was changed for this diagnosis.

The raw failure archive is commit `865740e`, directory `docs/reviews/2026_11_18_crystal_earned_batch_04`. All 20 manifest entries were verified against committed Git blob lengths and SHA256. The last earned save remains `56ad0fe5a8fbf0cc1c4b36d520129c05b62cfdac1f47c5c70298b9478ebd6121` (17 runs/wins, 5587 stardust, 143 shards, crystal depth 8). The stopped ledger is `2988b47d2ecc7b15e5730c0b12717c46d8c0f76252f521f26d9fbcd1cecb388a`.

## What the complete log establishes

All 69 complete events were parsed: one start, 30 progress records, 36 upgrade choices, one Boss spawn and one Boss defeat. `depth8_event_timeline.json` retains their original log line numbers and relevant fields; the full records remain in the immutable failure archive. No SCRIPT ERROR, ERROR, WARNING or Parse Error diagnostic was found. Absence of those diagnostics does not diagnose the timeout.

| Event | Game seconds | Driver wall seconds | Relevant state |
|---|---:|---:|---|
| Progress | 120.12 | 18.955 | 60/917 sampled frames blocked |
| Progress | 135.12 | 21.723 | 900/900 blocked; no sampled movement |
| Boss spawned | 384.1833 | not recorded | HP 100, level 34 |
| Progress | 390.27 | 103.809 | Boss HP 7888, dawn 0.8 |
| Progress | 405.28 | 110.212 | Boss HP 5639.66, dawn 0.8 |
| Progress | 420.30 | 116.454 | Boss HP 4689.53, dawn 0.8 |
| Boss defeated | 429.20 | not recorded | defeat count 1 |
| Last progress | 435.32 | 122.436909 | Boss absent, HP 100, dawn 0.972 |
| Last complete event | 439.22 | not recorded | level-37 upgrade: shears |

From the 120.12–135.12 window through the final progress window, every recorded movement sample was blocked. Sampled movement was zero except about 0.0054 units in the 390.27–405.28 window. Input pointed into the wall, with its direction approximately opposite the collision normal. This is evidence of the driver's ineffective movement around an obstacle. It is not evidence that the entire simulation stopped: game time, kills, upgrade levels, Boss damage and finally dawn continued advancing. The exact post-439.22 execution state is unknown.

The driver uses circle movement and enemy avoidance; this observation does not establish that a human-controlled player cannot escape. Changing movement would alter the test policy and cannot retrospectively repair this chain.

Boss defeat is positively logged, but it is not the victory condition. Frozen `NightWorld` raises dawn to at least 0.96 on the final Boss kill; `NightSession.advance_dawn()` then advances it using bloom, and the world emits victory only when dawn reaches 1.0, after pending upgrades are handled. The last progress was still at 0.972. No third-phase cast/skill coverage can be inferred from the kill event alone.

## Comparable timing evidence

Rates below are game seconds per driver wall second, measured between the first and last progress records. These exclude application initialization before the driver's clock starts and exclude the unobserved tail. They are headless simulation throughput, not rendered FPS. Different seeds, builds and battle states prevent a controlled performance comparison; production source was the same frozen commit throughout, while earned builds and game states differed.

| Depth | Last game / driver seconds | Whole sampled rate | Last three window rates | Log bytes |
|---:|---:|---:|---|---:|
| 1 | 435.32 / 107.899 | 4.036 | 2.615 / 2.360 / 2.585 | 184553 |
| 2 | 435.32 / 110.125 | 3.956 | 2.312 / 2.036 / 2.360 | 185517 |
| 3 | 405.28 / 96.419 | 4.206 | 2.249 / 2.476 / 2.260 | 181469 |
| 4 | 420.30 / 101.157 | 4.159 | 2.361 / 2.407 / 2.160 | 184189 |
| 5 | 390.27 / 91.765 | 4.255 | 2.580 / 2.987 / 2.469 | 180306 |
| 6 | 390.27 / 96.788 | 4.034 | 2.746 / 3.086 / 2.551 | 181188 |
| 7 | 435.32 / 120.680 | 3.610 | 2.599 / 2.557 / 2.655 | 181938 |
| 8 | 435.32 / 122.437 | 3.557 | 2.345 / 2.406 / 2.510 | 143837 |

Depth 8's last three windows do not show a throughput collapse; their rates increase. Its slowest window was about 1.995. Depth 7 completed at game 440.43 / driver 122.654777; depth 8 had later Boss defeat and was still below dawn 1.0 at its last progress. These facts make budget exhaustion while still progressing a plausible explanation, not a proven root cause or proof that extra time would necessarily succeed.

## The four different limits

- External 150 seconds: Python establishes the monotonic deadline before process creation. It covers process startup, application/world loading, gameplay and exit. The observed failure is this check, with entry duration 150.055 seconds.
- Driver 140 seconds: the clock starts only after app instantiation, menu selection, `start_run` and world/model binding. The callback checks it after checking the result page. No driver-limit terminal result is present. A startup cost over ten seconds could allow the external deadline to win, but this run did not record startup duration.
- Game time 1200 seconds and driver frame count 100000: these are independent simulation ceilings. The last observed game time is far below 1200. Progress sample counts are not an exact final `_frame_count`, so there is no final frame-count measurement; no simulation-limit terminal record exists.
- Restart timeout 45 seconds: the failed eighth attempt never reached the independent restart. Successful entry `wall_seconds` includes gameplay plus restart/checking, so depth 7's combined 168.607 seconds does not violate the per-gameplay 150-second limit.

Do not label `150.055 - 122.436909` as startup duration: that difference also includes time after the final progress sample and other unmeasured work. The existing logs provide no aligned process/driver timestamps to separate those portions.

The completed-case `entry.wall_seconds - result.wall_seconds` residuals for depths 1–7 are respectively 47.347899, 45.360000, 49.827725, 51.402457, 58.137490, 47.425521 and 45.952223 seconds (`timing_residuals.json`). These are **not** per-gameplay process startup measurements: the entry also includes the independent restart/readback process and validation/check work, whereas the result measures only the driver interval. Neither restart JSON nor the case summary provides separate process durations. The existing artifacts therefore cannot prove a roughly 20-second startup cost or apportion those residuals. The two clock origins nevertheless create a structural budget mismatch: 150 total seconds cannot guarantee 140 driver seconds whenever startup plus shutdown exceed the remaining ten seconds.

## CPU and log I/O boundaries

The runner redirects stdout/stderr directly to a file, not an unread pipe. It polls every 0.1 seconds and scans up to 65536 new bytes per iteration. The 143837-byte failed log and 69 structured events do not demonstrate a log flood; successful logs are larger partly because they contain terminal result payloads. File redirection does not prove disk writes were cost-free.

There are no process CPU-time samples, scheduler waits, disk write latencies, stack samples, or aligned startup stage timings. Thus CPU saturation, contention, startup/resource loading cost and blocking log I/O cannot be distinguished from these artifacts. No CPU, GPU, audio or I/O bottleneck is claimed.

## Minimal diagnostic protocol proposed, not executed

1. Keep the stopped chain and all its archives immutable. Any separately authorized diagnostic attempt gets a new ID, records `diagnostic_only`, references this failure ledger SHA and exact last verified earned save SHA, and uses an isolated copy. Its results must never be merged into the original chain or counted as new earned wins. No seed replacement or direct progression to 9/10.
2. First add only bounded observation to a separately versioned diagnostic harness: outer spawn/resume/first-output/exit timestamps; engine init/app-ready/run-start timestamps on the same engine clock; periodic page, game time, dawn, frame count and driver clock; timestamps around terminal reporting, settlement and quit. Keep events small and sampled. Preserve the original seven helpers and four frozen crystal QA files.
3. Add a lightweight outer-process sampler for CPU-time deltas, working set and cumulative process I/O counters. Those counters identify where to investigate; they do not themselves isolate stdout write latency. Record sampler cost and machine/engine exclusivity. Do not introduce a profiler, verbose per-frame logging, changed movement, or multiple simultaneous engines in the first diagnostic.
4. Validate instrumentation and parsing offline first, including independent timeout classifications. Only after an explicit engine window and approval of the separately versioned diagnostic protocol, run a bounded diagnostic with the same 150/140/1200/100000 limits, same frozen production, same seed and saved input. Preserve any further timeout as an additional failure. This document does not authorize or perform that execution.
5. Use the observations to decide the next change: measurable startup budget consumption, a stalled callback/page transition, ineffective obstacle navigation, or sustained simulation cost require different fixes. Do not simply raise the timeout and retry. If a timing-policy change later becomes justified, record its rationale and scope as a new protocol; the original failed chain remains failed.

An alternative supervision protocol can preserve the same **140-second gameplay allowance** while giving startup, gameplay and shutdown separate bounded watchdogs. Proposed design: a small `started` handshake marks the driver's clock origin; startup must handshake within an explicit finite startup budget; the engine keeps its own 140-second check; an outer gameplay watchdog measures the aligned 140-second deadline, with a separately specified small delivery/termination grace; a `game_finished` handshake transitions into a finite settlement/shutdown budget. No handshake, duplicate/out-of-order handshake, blocked callback, or expired phase is a technical failure, never an unbounded wait. Readback remains its own bounded process. All phase limits and grace values must be frozen in the new ledger before execution, with raw monotonic timestamps and clock-origin uncertainty recorded. This separates initialization overhead from the gameplay allowance without changing AI, seed, saved input or gameplay. It is a protocol proposal, not evidence that initialization caused this failure, and it has not been implemented or run.

The independent eight-test Boss baseline and spawn-warning repair candidate are separate workstreams and were not loaded during this analysis. Visual acceptance and natural crystal depth 8–10 completion remain unverified.
