# Fixed six-run uniform cache comparison

Six fixed release-template synthetic stress runs; descriptive only

Nearest-rank percentiles; strict frame_ms > 16.67; no dropped samples or overhead subtraction

All six process/evidence validations passed; no retry or additional samples. Window released.

| Pair | Execution | Metric | Baseline | Candidate | C - B |
|---|---|---|---:|---:|---:|
| 1 | 01_baseline / 02_candidate | mean ms | 15.8417 | 15.0758 | -0.7659 |
| 1 | 01_baseline / 02_candidate | P95 ms | 28.4220 | 27.4100 | -1.0120 |
| 1 | 01_baseline / 02_candidate | P99 ms | 35.6270 | 32.4080 | -3.2190 |
| 1 | 01_baseline / 02_candidate | >16.67 ms % (delta pp) | 28.4244 | 22.9842 | -5.4402 |
| 2 | 03_candidate / 04_baseline | mean ms | 15.1185 | 15.1263 | +0.0078 |
| 2 | 03_candidate / 04_baseline | P95 ms | 26.9680 | 27.1200 | +0.1520 |
| 2 | 03_candidate / 04_baseline | P99 ms | 33.4980 | 33.1940 | -0.3040 |
| 2 | 03_candidate / 04_baseline | >16.67 ms % (delta pp) | 23.3560 | 24.3386 | +0.9826 |
| 3 | 05_baseline / 06_candidate | mean ms | 15.1334 | 14.8752 | -0.2582 |
| 3 | 05_baseline / 06_candidate | P95 ms | 27.2890 | 26.9900 | -0.2990 |
| 3 | 05_baseline / 06_candidate | P99 ms | 31.6580 | 32.8730 | +1.2150 |
| 3 | 05_baseline / 06_candidate | >16.67 ms % (delta pp) | 23.6006 | 22.3792 | -1.2214 |

Raw GPU counters are preserved unchanged but unusable; no GPU benefit is inferred.
All observation and input cost remains included. Dummy audio excludes real audio-device cost.
These are artificial 180-active/184-resident runs, not natural play or mobile-budget proof.
Pairwise tail results are mixed. No candidate adoption or robust speedup claim follows from this batch.

Full original per-frame arrays are in each run's report.json; raw_evidence_manifest.json pins all evidence.
Screenshot context review is separate from deterministic pixel regression and commercial visual acceptance.
