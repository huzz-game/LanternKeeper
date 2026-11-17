# Boss warning-slot repair candidate — offline, not integrated

Base production: `cca4deefa219392ba9c75681fb4ea1a5775775ee`. The three proposed production paths also matched current HEAD at preparation time. Original test candidate `0fb6798` and actual eight-test result `0c2a18e` are unchanged. The original baseline remains 7 passed / 1 failed; this candidate does not repair or relabel that result.

`candidate.patch` is a reviewable three-file patch; `overlay/` contains exactly its resulting files. Neither has been applied to the working production tree or any natural-chain snapshot. `execution_plan.json` identifies the separately prepared short-path snapshot. **No engine has run this repair candidate.** Full snapshot static lint and targeted new-test lint report zero errors/warnings; reverse patch applicability was checked. Engine parsing, scene inspection, runtime tests, validation and visual acceptance remain pending. No UID was invented; overlays retain existing script resource paths and the isolated snapshot retains their original UID files.

## Proposed behavior

- At the existing cast-start point, after phase and hero lock are determined, plan ring positions in original slot/type order. The same 65-position search and arena clamp used by normal spawning determine legal points. Unplaceable slots are omitted.
- Query the real circular collision footprint radius through the same `WorldMover` shape-query implementation, collision mask and margin. Radius calculation is shared with `ShadowEnemy.setup()`. All enemy kinds currently use the same shadow-enemy prefab/mover settings; no new approximate collision system is introduced.
- Store planned positions and kinds on the casting enemy. Warning draw calls and resolution read that exact list. The 1-second windup, phase thresholds, 6-second cycle, ring count/types and effects remain unchanged.
- At resolution, check capacity without evicting an existing enemy, acquire from the existing pool, set up at the exact stored point and recheck it with the acquired enemy's actual mover. If newly blocked, release immediately. No new search, relocation, random fallback or late retry occurs.
- Clear slot arrays on new planning, resolution and the existing setup/release reset path. World stop/start already releases the pool, so it uses the same reset path. Already active fog/eclipse death semantics are unchanged.
- Ordinary `spawn_enemy()` only replaces its HP multiplier expression with a shared helper also used by slot spawning. The expression, evaluation point and RNG ordering remain unchanged. `_place_enemy()` only extracts its candidate-position arithmetic into a shared helper; its ordered search and query remain the same.

Scope is three existing scripts: world coordination, enemy cast state/shared radius calculation and the existing mover query. No scenes, assets, tuning resources, save logic, AI movement, damage, worm erosion or old tests are changed by the patch.

## RNG and behavior limits

Planning consumes no RNG. Resolution preserves the old one-angle draw after each successful pool acquisition, although that angle no longer places a temporary random spawn. On common unobstructed/capacity-available paths, this preserves that draw count and timing. Invalid-at-plan slots are omitted, and cases where the former random first placement would have failed now differ; consequently RNG consumption and later trajectories are not guaranteed equivalent for every case. The new behavior intentionally removes random fallback and relocation. This candidate must not be presented as identical natural-play evidence or spliced into a frozen earned chain.

Each `WorldMover` owns one independent query circle allocated at instance initialization. Planning reuses it by setting its radius, without mutating the active enemy's footprint or allocating a fresh circle for each candidate point. The existing per-query `PhysicsShapeQueryParameters2D` allocation is deliberately unchanged. The small cast-time query cost is unmeasured. No measured performance improvement is claimed.

## New requirements, separate from old characterization tests

`test_boss_warning_slots.gd` contains eight **unexecuted** tests:

1. Six locked third-phase slot types, no spawn before one second, exact resolution, once only.
2. Empty first-phase ring and all-round second-phase ring.
3. Boundary positions: actual warning call arguments equal eventual spawn positions.
4. Real static obstacle: legal point planned once, warning and spawn use the same point.
5. An obstacle moved during windup cancels invalid slots, with no relocation, pool leak or late retry.
6. Full pool cancels without eviction or delayed fill.
7. Partial capacity uses the first available planned slots exactly once.
8. Nonzero slots clear on release, reuse with another Boss identity, stop and restart.

The warning-capture scene inherits the original obstacle fixture and overrides only the draw-call sink to record center arguments. It does not supply rendered visual evidence. Its inherited tree still requires `inspect_scene` after import in an authorized window. The old injected-placement characterization is expected to no longer describe repaired behavior because the second placement is removed; its old report and test remain preserved rather than rewritten.

`worm_failure_analysis.md` narrows the separate failed baseline test using frozen source. It does not contain invented final coordinates or a speculative root cause. No worm fix is part of this candidate.

## Execution gate

Only execute in a new explicitly granted engine window with isolated user data. Import first; inspect the new inherited capture scene with raw dispatcher result parsing, then run the new suite through the normal deferred mini runner (not direct test-file `--check-only`). Preserve bounded process cleanup and raw failures. Before integration, require full validation, relevant runtime diagnostics, unchanged old lifecycle tests where their requirements still apply, and rendered warning review. The existing baseline failure and every future failure remain visible.
