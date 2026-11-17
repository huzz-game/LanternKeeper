# Movement diagnostic scheduler

Status: tools implemented; first v1 baseline import exited cleanly but its metadata
gate fail-stopped on 16 missing PNG import sidecars. No behavior or performance result.
This is a separate editor-executable diagnostic, not a release benchmark or art approval.
The production source and completed six-run release experiment are unchanged.

The prepared source is `a8857ac897db20b95ee9377b074e51b1d50cb4ab` from
`build/movement_diagnostic_a8857ac`. The existing counter/timestamp hooks and common
observer are copied byte-for-byte. The new driver only exists in isolated projects.

## Offline use

```powershell
build/visual_venv/Scripts/python.exe tools/tests/movement_diagnostic/test_scheduler.py
build/visual_venv/Scripts/python.exe tools/tests/movement_diagnostic/run_diagnostic.py
build/visual_venv/Scripts/python.exe tools/tests/movement_diagnostic/run_diagnostic.py --prepare --root E:/m3
```

Default invocation prints the schedule and cache-path precheck. `--prepare` requires
a new root; it copies the already-frozen runtime and fixtures, not unrelated docs or
another repository snapshot. It pins tools, source manifests, common observer and
the exact 4.7.2 engine SHA, visual Python executable and Pillow/NumPy versions.
Use the existing visual venv shown above; the default embedded Python has no Pillow.
It does not launch an executable. Each project has its own
import cache; every execution has new APPDATA/LOCALAPPDATA/TEMP directories. The
path precheck includes the observed 64-hex shader directory and 40-hex cache file,
plus a longer shader-class envelope, strictly below 240 characters.

## Assigned engine window only

```powershell
# One stage per invocation; inspect its retained result before the next invocation.
build/visual_venv/Scripts/python.exe tools/tests/movement_diagnostic/run_diagnostic.py --root E:/m3 --preflight-next
# Only after all 15 preflight stages pass, and a measurement window is assigned:
build/visual_venv/Scripts/python.exe tools/tests/movement_diagnostic/run_diagnostic.py --root E:/m3 --measurement-next
```

Do not run these while another chat owns the engine window. No command loops,
automatic retries, recovery of interrupted stages, or additional samples are built in.
The persisted `running` state and exclusive lock prevent retry after interruption.
All errors fail-stop the batch and preserve evidence. A failed fixture must be fixed
and reviewed before preparing another batch; do not silently restart the nine samples.

Preflight order: three bounded imports, three normal-entry parse/scene inspections,
then B/B-repeat/C/T at 1280×720 and 1920×1080, then offline comparisons. The bootstrap
defers loading the behavior script until real project autoloads exist. Never replace
this with `--script test_file.gd --check-only`. Successful teardown calls and checks
`AudioManager.shutdown`, then waits two frames before quitting. Error/warning/leak
logs remain hard failures; exit code alone is insufficient.
Generated script UID sidecars are accepted only for pinned scripts missing a sidecar,
then their bytes are frozen after each variant's initial import.
Protocol v2 also admits exactly 16 missing MapFrame PNG `.import` files reviewed in
`f73529f26b82aa152eb8350b32ae527de064c49b`. Their source PNG hashes must match the
frozen baseline; `source_file`, cache path, destinations and every import parameter
must match the committed metadata hash, excluding exactly one generated UID line.
After first import the complete bytes, including UID, are locked. Unknown new files
remain rejected. The failed v1 workspace `E:/m2` and its evidence are preserved;
v2 uses the fresh `E:/m3` workspace, not a reset or retry of the failed batch.

The fixture manually advances 600 steps at 1/60 s with automatic callbacks frozen.
It exercises native swept movement, zero motion, deterministic obstacle pursuit,
same-frame pool reuse, the real 180/184 population and pool order, ordinary damage,
far-shield early return, and radius changes after an elite dies. Fixed captures at
steps 0/120/360/600 retain position, force, wall response, avoidance, HP/flash/reveal,
animation, material and RNG state. It does not simulate the complete combat loop,
claim natural play, replace broader gameplay QA, or compare against approved art.

State traces must match exactly across all four executions at each resolution.
C/T call counters must match; only timestamp totals and mode are excluded from that
counter comparison. Baseline repeats must also match. `tools/visual_compare.py`
produces full RGBA differences, overlays and left/right region metrics; exact pixels
are required, without transforms, masks or tolerance relaxation. Any shader-time or
driver nondeterminism fails this gate and must be investigated, not hidden.

Nine measurements remain **B,C,T / C,T,B / T,B,C**, seed 1117, 1280×720, 180 active /
184 resident, warmup 10 s, sample 20 s, external 60 s cap, ANGLE, Dummy audio, VSync
off, unlimited FPS. Fixed FPS is used only for the behavior fixture. The observer
uses real process-frame wall intervals and rejects fixed-FPS measurement runs.

Reports retain all raw samples, nonces, engine/source integrity, actual settings,
fresh-profile evidence, pool history, counters, diagnostic physics steps, screenshots
and complete logs. GPU samples are retained but are not treated as usable GPU timing.
B/C describes total observed counter perturbation; C/T describes additional timestamp
perturbation. No overhead subtraction, production performance conclusion, or automatic
optimization decision is made. After sample nine, status is `complete_pending_review`.

Pending assigned-window validation: engine parsing, actual scene-tree inspection,
import sidecar behavior, audio drain, deterministic state/pixel comparisons, then
the nine diagnostics. Offline lint/tests do not establish these runtime properties.
