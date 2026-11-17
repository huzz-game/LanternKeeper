# Enemy uniform cache release comparison: do not adopt

Decision on 2026-11-18: **reject this candidate; retain the original production
`shadow_enemy.gd`**. The coordinator independently verified all six runs and screenshots.
No retries, added samples, candidate merge or GPU benefit claim is authorized.

The assigned exclusive window ran exactly B/C, C/B, B/C using the frozen controller,
new clean exports and unchanged external probe. Each used seed 1117, 1280x720,
Compatibility/ANGLE on Intel UHD 630, Dummy audio, 10 seconds warmup, 20 seconds sample,
180 active / 184 resident enemies and a 60-second process limit. Process durations were
55.375, 48.976, 52.868, 44.781, 48.974 and 44.897 seconds. All process/integrity/evidence
checks passed. The engine window was released before statistics were calculated.

| Pair | Metric | Baseline | Candidate | C minus B |
|---|---|---:|---:|---:|
| 1 (B/C) | Mean ms | 15.8417 | 15.0758 | -0.7659 |
| 1 | P95 ms | 28.4220 | 27.4100 | -1.0120 |
| 1 | P99 ms | 35.6270 | 32.4080 | -3.2190 |
| 1 | Frames >16.67 ms | 28.4244% | 22.9842% | -5.4402 pp |
| 2 (C/B) | Mean ms | 15.1185 | 15.1263 | +0.0078 |
| 2 | P95 ms | 26.9680 | 27.1200 | +0.1520 |
| 2 | P99 ms | 33.4980 | 33.1940 | -0.3040 |
| 2 | Frames >16.67 ms | 23.3560% | 24.3386% | +0.9826 pp |
| 3 (B/C) | Mean ms | 15.1334 | 14.8752 | -0.2582 |
| 3 | P95 ms | 27.2890 | 26.9900 | -0.2990 |
| 3 | P99 ms | 31.6580 | 32.8730 | +1.2150 |
| 3 | Frames >16.67 ms | 23.6006% | 22.3792% | -1.2214 pp |

Equal-weight averages of the three run statistics are B/C mean 15.3645/15.0258 ms,
P95 27.5597/27.1733 ms and P99 33.5943/32.8250 ms. These averaged quantiles are NOT
quantiles of concatenated frames. The approximately 2.2% mean improvement is not stable:
pair 2 mean/P95 regress and pair 3 P99 regresses. Three pairs do not establish a robust
improvement. No follow-up samples will be added to seek a pass.

Equal-weight mean slow-frame ratios are 25.1270%/23.2340%; counting all captured frames
instead gives 25.0768%/23.2290%. Every frame is included; nearest-rank percentiles and
strict `frame_ms > 16.67` are used. No probe/input/observer cost is subtracted.
GPU raw values, including zeros and implausible spikes, remain verbatim and are unusable.
Dummy audio does not measure real audio-device cost. Synthetic stress is not natural play,
mobile performance acceptance or whole-game visual signoff.

## Evidence and reproduction

`evidence/` contains 38 byte-preserved records (~2.14 MB): each run's full per-frame
`report.json`, logs, request and result, series state, release record, raw manifest,
paired statistics, offline analyzer, screenshot-context review and rejection decision.
`archive_manifest.json` hashes every archived file. Run `verify_archive.py` to check them;
`--index` additionally checks staged Git blobs. `.gitattributes` prevents evidence EOL changes.

The six screenshots remain at the original local paths recorded in
`evidence/screenshot_review.json`; their hashes also appear in `raw_evidence_manifest.json`.
They show actual HUD/player/enemies/flowers, with no missing image or empty scene.
Dynamic enemy positions differ, so they are context checks, not same-frame equivalence.
Images, executable copies, ZIPs and user/cache data are intentionally excluded from Git.

The original frozen controller/spec, clean-export manifests and correctness history are
archived in `../2026_11_18_enemy_uniform_cache_correctness_export/` (commit `6a51e03`).
The runtime candidate was never adopted. Production retains SHA-256
`80e1dcf6bcc84b1a5d86dd36acb0b70e1925824c40f800a72ee9b05accd58778`.

The analyzer is offline-only and was run at the original build location. It verifies
copied report/log/image bytes against the isolated run output before deriving statistics;
re-execution needs those original local paths or restored evidence copies. The frozen
controller state deliberately remains `complete_pending_review` as emitted by the
controller; the later screenshot review and decision are separate records, not edits to raw state.
