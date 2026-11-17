# Strict earned meadow chain — second bounded batch

The existing chain resumed for exactly two natural attempts, meadow depths 3 and 4, with seeds 1119 and 1120. Both won and passed independent process restart/readback. The active ledger remains `ready`; the chain is **not complete**. Next authorized continuation is meadow depth 5, seed 1121. No fifth attempt was started, and no engine remained after the batch.

Production remains frozen at `cca4deefa219392ba9c75681fb4ea1a5775775ee`. The same source snapshot, drivers, profile and active ledger were reused without reimport or reconstruction. Later UI changes and the isolated mask candidate were not included. Pre/post source manifest and current save hashes were checked. All meta buildings remain zero.

Active ledger (use this original path for a later authorized resume):
`E:/code/huzz-game/LanternKeeper/build/strict_earned_chain/20261118_041809_6464/ledger.json`

This directory's ledger is a read-only batch-end copy. The first batch and frozen helper sources remain in `../2026_11_18_strict_earned_batch_01/`. Its earlier ledger stays unchanged as historical evidence.

| Meadow depth | Seed | Hero | Earned stardust | Earned shards | Cumulative stardust / shards | Run + readback wall seconds |
|---|---:|---|---:|---:|---|---:|
| 3 | 1119 | 阿萤 / ah_ying | 277 | 7 | 712 / 10 | 141.280 |
| 4 | 1120 | 阿萤 / ah_ying | 311 | 8 | 1023 / 18 | 141.332 |

Both result logs report victory and both restart validations pass. Depth 3 unlocked meadow 4; depth 4 unlocked meadow 5. Crystal remains depth 1. Current runs/wins are 4/4, and the existing 花铃 unlock is retained. Neither attempt bought it again or switched away from 阿萤. No extra currency, pre-unlock, fixture progress or revive was injected; no attempt was repeated.

Exact saved bytes (`profile_after_run.json`) match these SHA-256 values:

- After depth 3: `f15e727bfeaa2365a4a5e1ba82d6f33e4612742f6f2453318350538ef8fff1c7`.
- After depth 4 / current save: `2fa71f53d43e456ddb4c889f91b5bae0d16160bc603b045789e094ed6f032787`.

Current actual save stays at:
`C:/Users/wps/AppData/Local/Temp/lantern_strict_earned_7i5xq07l/users/earned/userdata/Godot/app_userdata/Lantern Keeper/lantern_profile.json`

The existing limits remain 150 seconds external gameplay, 140 seconds driver time, 45 seconds independent restart, 540 seconds per batch, at most two attempts. A natural defeat, technical failure or interrupted running ledger must stop permanently rather than being retried or patched to ready.

Game elapsed times 417.03 and 405.8 seconds are simulation time, not wall FPS. These automated headless fixed-60 tests cover cumulative meadow depths 1–4 only; they do not establish ten-depth completion, two-map completion, rendered performance, human difficulty or visual acceptance. Full raw outcomes, decisions/observations, logs, independent restart records and exact saved files are retained. No production file was edited by this batch.
