# Movement diagnostic: source preparation, no engine execution

The coordinator selected movement/transform/collision attribution after rejecting the
unstable uniform cache. This archive contains only offline preparation, not validated
runtime behavior or performance results. QA and Photo retain their assigned engine windows.

Frozen source: `a8857ac897db20b95ee9377b074e51b1d50cb4ab`.
The three independent local projects are in
`build/movement_diagnostic_a8857ac/projects/{baseline,count_only,timed}`.
Each has 1,314 original Git files plus one diagnostic Script helper. Only the two
instrumented variants change four runtime files, with exactly reconstructable originals.
No original production file or formal six-run bundle/spec/tool/package was changed.

Read [the preparation details](evidence/README.md) for the source boundaries and limitations,
[measurement contract](evidence/measurement_contract.json) for nine mutually exclusive wall
span IDs and seven runtime radius-source IDs plus the external bucket, and
[proposed run plan](evidence/run_plan.json) for preflight and B/C/T, C/T/B, T/B/C.
The plan is not engine authorization and the executable scheduler is not yet implemented.

- [Counter-only source diff](evidence/count_only.patch)
- [Timed source diff](evidence/timed.patch)
- [Independent observer diff](evidence/observer.patch)
- [Offline audit](evidence/offline_audit.json)
- [Source snapshots](evidence/source_snapshots/): four original/instrumented runtime files,
  their existing UID files and the three helpers; new helper UIDs require a future import.

Full static project lint passed for all three copies, with zero errors/warnings. The audit
reconstructs original runtime bytes, verifies both hook variants match, verifies that the
count-only helper has no timestamp calls, and checks production/formal bundle integrity.
Static checks do not establish engine parser success or behavioral equivalence. The common
observer still measures whole-frame wall time in all variants; only movement spans omit
timestamps in counter-only. Probe overhead remains included, never subtracted.

`archive_manifest.json` pins every original copied byte. `verify_archive.py` checks the
archive; `--index` additionally checks Git staging. No full project trees, caches, binaries,
images or user state are stored here. Reproducer scripts are original path-sensitive
snapshots: restore them to their documented build location before use in a fresh checkout.
Do not execute them directly inside this archive or replace existing evidence outputs.

Next work requires separate review: engine import/parse and observer inspection, bounded
behavioral/state/pixel equivalence, then only an explicitly assigned diagnostic window.
No optimization, shortened collision cadence, cached radius, reordered gameplay call,
changed flash/flower sway or production-performance claim is part of this preparation.
