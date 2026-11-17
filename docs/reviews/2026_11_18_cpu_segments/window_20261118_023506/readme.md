# CPU investigation: preflight passed, first sample rejected

Frozen runtime source: `4ae891ee2e76a0320d8e5b3a92f6f7a2839758c7`.

## Outcome

This attempt is failed, with no accepted performance runs. The exclusive engine window was released after the first rendered run failed its post-run structural assertion. No optimization, production change, automatic retry, or threshold relaxation was performed. The earlier two parser failures remain preserved in their original sibling directories.

All three imports, all nine driver parser checks, exact behavioral equivalence over the 120/360/600-step checkpoints, and 27 synthetic timing calibration loops passed. The byte audit verified 24 analysis scripts as UTF-8 with no BOM, no CR, and no external probe property assignments; all 1249 baseline committed files matched their recorded hashes. Removing instrumentation reconstructed the original six runtime script bodies, and count-only/timed sources were identical.

## Rejection and verified cause

`01_baseline.json` reports a completed rendered fixture with 1125 frames, 77 population observations, and no engine diagnostics. The existing shared result validator passed. The extra assertion then rejected `first_enemy_index != 0`.

Every observation had 180 active enemies, 184 instantiated enemies, and `first_enemy_index = 183`. The new analysis driver defined this field as `_world.enemies[0].get_index()`, which is the first active enemy's sibling index. The historical contract instead used `_world._enemy_pool.get_child(0).get_index()`, the first pool child's sibling index. The historical definition is preserved at `docs/reviews/2026_11_18_three_way_render_prepare/sources/baseline/tools/profile_rendered_night.gd:223`.

This is an analysis-field semantic error. It is not evidence of a production pool structure change. The run remains rejected; changing its interpretation retroactively would not complete the missing balanced C/T runs. The process inventory after stopping contained no Godot process.

## Limits

No instrumented performance run was reached, so no CPU hotspot or instrumentation perturbation conclusion is available. The baseline raw frame interval was mean 17.7783 ms, P95 30.496 ms; this is retained only as rejected-run diagnostic evidence, not a validated performance comparison or release claim. The synthetic calibration is not subtracted from gameplay timing. Inclusive spans overlap and exclusive self time is not measured. GPU unavailability must not be represented as zero GPU cost.

## Natural ten-depth feasibility (read-only review)

The existing `tools/tests/progression/verify_progression.py` supports earned progression to depth 10 using a fresh dedicated profile, two attempts per bounded batch, and `--resume` on the same frozen ledger. Each attempt naturally settles, saves, exits, starts a second process, and checks the profile and menu unlocks. It cannot be invoked as `--runs 10`; the orchestrator must run bounded batches and stop after verified depth-10 victory. A technical failure blocks continuation. A natural defeat is a technically valid outcome and the current driver may retry that same earned depth, so an external stop-on-defeat policy would be needed for a strict single-attempt-per-depth chain.

The inherited public input policy remains radius-105 movement with the existing near-enemy avoidance, actual offered upgrade choices, and existing skill commands. Each gameplay process has the existing 150-second external cap (140-second driver guard); each independent readback process has a 45-second cap. No caps should be extended. Existing earned-depth 1/2 records took 138.633/140.517 seconds including readback, so ten first-attempt successes suggest roughly 23–25 minutes plus initial import/validation. A conservative process-cap budget is 32.5 minutes plus initial setup; natural defeat or timeout can prevent reaching depth 10 and must be reported.

Freeze one uninstrumented, explicitly identified production commit for the entire chain, preserve its manifest and tool version, start a genuinely new profile, and reuse the same snapshot/ledger across batches. Do not resume the earlier two-depth save or copy a fixture profile. The existing earned driver buys Hua Ling once real earned shards suffice, through the real command, while continuing to play Ah Ying; this behavior should be disclosed if reused unchanged. No natural long-chain process has been started by this task.
