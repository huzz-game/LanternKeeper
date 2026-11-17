# State equality and provenance audit

Prepared offline, 2026-11-18. Actual captured JSON does not exist yet; these findings concern the driver, probe and comparator source.

|Data|Handling|
|---|---|
|`trace[*].state` and `frames[*].state`|Exact comparison; only gameplay/visual state, uniform readback, shared-material boolean and pool counts. No `_submitted_*` fields.|
|Texture `resource_path`|Stored unchanged. Expected static `res://...` resource/subresource paths. Reject absolute filesystem paths found anywhere in state; do not strip or replace paths. Remaining resource identity differences must be investigated.|
|`source_sha256`|Intentionally differs B/C. Each side must match its pinned hash from manifest.json; not included in state equality.|
|`probe_sha256`, `driver_sha256`|Must match across compared runs; frozen overlays are separately byte-verified.|
|Engine build, renderer, seed, resolution, step count|Must match. Requested/actual image dimensions and full step coverage are checked.|
|Absolute output directories|Only comparison-report provenance and self-repeat gate association; excluded from behavior comparison.|
|Process frames, object IDs, RIDs, absolute project path|Not serialized into compared state. Same-frame operations assert frame identity locally without comparing global frame counters across processes. Material sharing is checked inside each process, not via cross-process RID equality.|

The original fixed scene material remains shared; only per-instance uniform values vary. The comparator checks baseline self-repeat before accepting B/C comparison. Any failed probe assertion, incomplete capture, provenance mismatch, state difference or RGBA difference is a correctness failure. No normalizing, masking, or deleting mismatched state fields to obtain a pass.

Frozen source proof: `frozen_projects.json` records all 4,734 baseline Git files verified byte-for-byte, all other candidate files identical, and exactly one runtime difference. Three validation scripts are identical on both sides. `frozen_file_manifest.json` retains every original Git blob ID and SHA256. Both source roots lack `.godot` and are not imported.

Timing remains blocked pending BOTH successful correctness verification AND the coordinator's explicit timing window. Exact speed protocol remains B/C, C/B, B/C (six runs, three pairs).
