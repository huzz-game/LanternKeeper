# CPU investigation preflight stopped

Frozen production source: `4ae891ee2e76a0320d8e5b3a92f6f7a2839758c7`.

The authorized exclusive window stopped after 50.12 seconds. Baseline import passed with no source-manifest changes. The following parser check failed at `res://tools/profile_cpu_segments.gd:93`: `Cannot assign a new value to a constant`, on `CPU_PROBE.enabled = false` in the added analysis driver.

No behavior equivalence, clock calibration, or rendered performance sample was completed. `summary.json` has `ok=false` and an empty `runs` array. No automatic repair/retry was attempted, and no production code was changed. Process inventory after termination contained no Godot process. The coordinator was notified that the exclusive window was released.

The planned method remains unvalidated: three variants (unmodified runtime with common observer, count-only instrumentation, timed instrumentation), 28 inclusive wall-elapsed segments, fixed-step behavioral comparisons, explicit overhead calibration, then nine balanced 10-second warmup / 20-second observation runs. Parent and child segments overlap; exclusive time is not measured. Native physics monitors are context only. GPU measurements of zero must be treated as unavailable. This preflight failure provides no evidence about the remaining gameplay bottleneck or release performance.

Raw evidence is preserved in `baseline_import.log`, `baseline_profile_cpu_segments_parse.log`, `baseline_frozen_manifest.json`, `failure.txt`, and `summary.json`. A future offline revision can encapsulate probe state updates in static methods, followed by a newly authorized validation window.
