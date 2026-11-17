# Exact mask cache: release-template comparison, not adopted

Experimental e4acf523afa8e272bf04746d4c6c7ec4b14457e6 is not merged into main.
The original 03:38 cca4dee delivery is the baseline. Before the candidate edit,
all 1465 input manifest entries exactly matched that delivery's input manifest.
The candidate adds only BloomField mask caching and excluded regression tests;
the excluded comparison helper is also recorded. All 34 state/RF/full RGBA pairs
and 106 tests passed in the separately archived equivalence evidence.

Candidate then passed 95/95 full-scene fuzz smoke (two existing lifetime/quit info
findings, zero warnings/errors), release export, standalone headless startup and
real default-ANGLE window startup/WM_CLOSE. This diagnostic package is not the
new public delivery and does not contain the later cf90342 result layout.

Six runs use B/C, C/B, B/C order, seed1117, 180 active of184 resident enemy objects,
10 seconds warmup +20 seconds measurement with a 60-second process bound,
1280x720 ANGLE/D3D11 UHD630 and Dummy audio. The unchanged external release probe
loads each copied package through one reviewed override.cfg. ZIP/EXE/DLL bytes,
prepared scripts/config, population contract, nonce, isolated saves and clean
shutdown pass each run. All six actual frames were inspected by the root agent.
No failed attempt was replaced, no sample was dropped, and probe/input cost was
not subtracted. GPU counters are zero-only or impossible on this adapter and are
unusable; raw values are kept rather than reported as GPU performance gains.

Mean of the three per-run frame means: baseline15.30313ms, candidate15.17313ms
(0.85% smaller). Mean of per-run P95:27.21267ms ->27.26033ms (slightly worse).
These are means of statistics, not pooled percentiles. Pair2 is also slightly
worse in mean. The observed differences do not establish a stable improvement
or fix the pressure long-frame problem. Decision: retain the experiment/evidence
and do not adopt the additional cache in production. No further retries are
scheduled for this unchanged candidate.

The exported candidate ZIP remains in build/bloom_mask_candidate/release_export;
its hash/source/EXE/dependency manifest is in export/report.json. Raw output and
runner/tool sources are archived here; the source branch and original captures
remain available for reproduction. No visual-reference threshold is changed.
