# Enemy instance-uniform cache: offline candidate

Latest checkpoint: authorized correctness checks completed; `correctness_result.json` is
authoritative. Both sides passed 38 unique relevant tests, final validate/lint, and both
resolutions' exact 23-state image/state gates. Baseline Boss WAV exit retention was confirmed
and resolved in the identical verification-runner teardown only, with original evidence
preserved. No production adoption or performance test has occurred. Window released.

Date: 2026-11-18. Base: cca4deefa219392ba9c75681fb4ea1a5775775ee (also recorded in manifest.json).
Status: source-only preparation; complete frozen baseline/candidate copies and identical verification overlays now exist. Full-project static lint is clean on both. No engine, import, runtime test, pixel test, performance run or production change. Not based on rejected mask-cache candidate e4acf52. No claimed speedup.

## Exact change

Only entities/enemies/shadows/shadow_enemy.gd changes. candidate.patch is the complete diff. The unchanged .gd.uid accompanies both source copies. Each ShadowEnemy owns one fixed Sprite2D in the scene and two non-static float cache fields; no dictionary, shared material mutation, sprite replacement or material duplication is introduced.

- Initial cache sentinel NAN means no submission yet. setup always submits flash_amount=0 and edge_light=0 and records each value immediately after its setter. It never takes the cached conditional path.
- Every live tick still advances animation, decay, reveal, movement, avoidance, modulate, squash, pop, flip and transforms. Only the two setter calls become conditional on exact != comparison with the last submitted value.
- edge_light compares the final _reveal after move_toward, not lit or _was_lit. Direct fixture assignments before a tick therefore remain observable.
- flash_amount is computed every tick from the original full expression, including the current Settings.reduce_flashing. Cache the final product, not flash_left. No epsilon, quantization, clamping, altered arithmetic order or changed threshold.
- queue_redraw remains unconditional at its original location. No mask cache or redraw optimization is included.
- release leaves the cache describing the still-installed values; setup resets both uniforms unconditionally on reuse. No extra release-side rendering behavior is added.

## Caller and lifecycle evidence

Frozen supporting files and hashes are in evidence/ and manifest.json.

ObjectPool prewarms scene instances in their permanent container. acquire marks the object active and defers process_mode=INHERIT; release hides it, invokes on_pool_released and defers DISABLED. Latest deferred activation must win on same-frame release/acquire. NightWorld.spawn_enemy always calls setup after acquire, before placement and appending; placement failure releases immediately. stop releases all. Death removes/releases the enemy, and a mist death immediately spawns four round enemies, making same-frame reuse relevant.

NightWorld._tick_enemies calls tick and then overwrites low-health witch sprite.modulate.a to 0.22 or 1.0 based on distance. The next tick must still reset the full modulate before that world override; uniform equality must never return early from tick. SpriteFrameAnimator changes texture/frame state, not material or uniforms. Frozen runtime search found the two enemy uniforms written only by ShadowEnemy setup/tick; the capture fixture assigns _reveal directly. Its current assignment is after tick(0.3), so preserve both that exact fixture ordering and a separate pre-tick assignment regression. Direct field assignment alone must not acquire a new immediate-render side effect.

No runtime caller replaces this fixed sprite/material. If a future caller externally sets these uniforms or replaces the sprite/material, that caller needs explicit cache invalidation; this candidate does not add speculative polling or widen its scope.

## Planned regressions after an engine window is assigned

Use the separate full frozen baseline_project/candidate_project roots now prepared in this folder. Each must get separate .godot, TEMP/TMP, APPDATA/LOCALAPPDATA and user data when execution is authorized. No import cache exists yet. Do not import the shared production checkout. Keep the normal project validation and relevant existing tests, including pool reuse, animator, enemy identity, boss casts and world movement. Identical targeted uniform tests are installed in both frozen copies.

|Case|Required observation|
|---|---|
|First setup and repeated setup|Both actual instance uniforms and caches are exactly zero, including setup after nonzero values; setup writes are unconditional even when caches already say zero.|
|Dark and lit plateaus|After stabilization, repeated ticks retain exact state and animation progression; unchanged uniform submissions stop, not the rest of tick.|
|Light entry/exit and rapid toggles|All intermediate _reveal values, entry marker timing and final endpoints match baseline; transitions remain submitted.|
|Direct _reveal fixture|Test fractional and endpoint assignment before delta=0 and positive-delta ticks, plus the original fixture's post-tick assignment; no setter tied only to lit changes.|
|Hit and decay|Nonlethal hit sets flash_left to 0.09; zero and positive deltas, repeated hits, decay through zero and a following plateau preserve final uniform values and transform squash.|
|Live reduce_flashing changes|With nonzero flash_left, toggle false/true/false at delta=0 so final amount changes without changing timer; repeat with positive deltas and flash_left=0. Restore settings after test without writing configuration.|
|Death and pool lifecycle|Dead tick remains a no-op; release hides and clears original state; same-frame reacquire + setup has zero uniforms and original animation. Repeat across round/mist/witch entries and placement-failure release. Verify process mode after deferred operations.|
|Shared material isolation|Two real enemy scenes share the material resource but have distinct instance uniforms. Give different reveal/flash values, update only one, release/reuse one, and verify the other is unaffected.|
|Witch alpha and recovery|Use actual world tick: below half HP at both distance sides, then healed HP and setup/reuse. Alpha must become 0.22/1 and return correctly; no cached modulate.|
|Other behavior|Movement/knockback/root/slow/avoidance, bat light entry, blink/cast animation, texture/frame, flip, scale, position, visibility, shadow and all timers equal baseline for the same inputs.|

Record per-step public/gameplay state, relevant private state, animator state, transforms/modulate and actual get_instance_shader_parameter results. Compare equivalent baseline/candidate fields exactly, excluding the candidate-only cache fields and unstable object/RID identifiers. Check material sharing inside each run, not cross-process resource IDs. Getter precision assertions should compare engine-read values to baseline readback; avoid confusing shader float32 transport with changed simulation state.

Submission counting, if needed, belongs in separate diagnostic copies with counters immediately adjacent to the actual setter calls (including setup). Keep instrumentation out of timed and pixel runs. Readback equality proves correctness but alone does not prove fewer submissions. Do not use a Python emulation as proof of Godot behavior.

## State and pixel comparison

1. Use deterministic scene state, same seed, input/delta schedule, enemy/container ordering, camera, resolution, settings and exact chosen simulation steps. Cover entry, plateau, hit peak/decay/zero, setting toggle, witch alpha, two-enemy isolation and same-frame reuse. Do not let elapsed wall-clock time choose the captured frame.
2. Capture actual engine output at 1280x720 and 1920x1080 after rendering the specified state; record engine build, renderer, source hashes, seed, step, settings and screenshot origin. Include the existing full fixture unchanged, explicitly labeled controlled fixture rather than natural play.
3. First repeat baseline against baseline to verify capture determinism. Compare full RGBA without alignment, crop, recoloring, masks or relaxed thresholds. Expect zero changed pixels for this rendering-preserving optimization; export raw equality metrics, difference and overlay with tools/visual_compare.py using unchanged strict settings. Any difference remains a failure to investigate, not a tolerated performance tradeoff.
4. Keep gameplay-state parity and pixel parity as independent gates. Passing either one alone is insufficient.

## Performance comparison, only after correctness gates

Use the coordinator's accepted frozen workload and metric definitions, same enemy load/input/seed/duration and rendering environment, no concurrent QA/Godot/GPU task. Warm up consistently; run exactly SIX runs in THREE pairs: B/C, C/B, B/C. Retain every raw result and record noise/outliers without selectively discarding losses. Do not expand this to six pairs or repeatedly add samples to seek a pass. Run uninstrumented copies. Report full frame/CPU measurements and relevant segment median/tail values with paired deltas; setter count reduction is not proof of end-to-end improvement. Decline the candidate if evidence or net benefit is insufficient or unstable, just as for the rejected mask cache.

## Offline checks completed

Source extracted directly from the pinned commit; replacement anchors each matched once; candidate contains only the four displayed diff hunks and the original queue_redraw count. Production shadow_enemy.gd still matches cca4dee at preparation time. Full copies contain all 4,734 tracked files per root, verified against Git, plus the three identical verification scripts. Only shadow_enemy.gd differs between roots. Hashes and evidence recorded. Both full-project static lint reports have zero errors/warnings; no engine/runtime/visual/performance pass is asserted. Await an explicit correctness engine window; after correctness passes, await a separate explicit timing window. Do not run performance after failed correctness gates.
