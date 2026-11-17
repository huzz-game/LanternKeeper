# Strict earned meadow chain — fourth bounded batch

The existing ready ledger resumed for exactly two natural attempts, meadow depths 7 and 8 with seeds 1123 and 1124. Both won and passed independent restart/readback validation. The ledger remains `ready`: cumulative 8 wins in 8 attempts, next depth 9 / seed 1125. **The ten-depth chain remains incomplete.** No ninth attempt was started, and the engine window was released after this batch.

Production remains the original `cca4deefa219392ba9c75681fb4ea1a5775775ee` snapshot. The controller, drivers, snapshot and profile were reused unchanged, without a reimport/rebuilt chain. Later UI and mask candidates were not included. Pre/post source manifest and current save SHA checks passed. Previous batch archives remain unchanged, with frozen helpers in batch 01.

Active continuation ledger:
`E:/code/huzz-game/LanternKeeper/build/strict_earned_chain/20261118_041809_6464/ledger.json`

The ledger copied here is read-only historical evidence, not the path to resume.

| Depth | Seed | Hero | Earned stardust | Earned shards | Cumulative stardust / shards | Driver wall seconds | Combined run + restart wall seconds |
|---|---:|---|---:|---:|---|---:|---:|
| 7 | 1123 | 阿萤 / ah_ying | 445 | 11 | 2215 / 48 | 93.517728 | 139.534 |
| 8 | 1124 | 阿萤 / ah_ying | 499 | 12 | 2714 / 60 | 97.701106 | 144.629 |

Final state: runs/wins 8/8, meadow depth 9, crystal depth 1, 2714 stardust and 60 shards. 花铃 remains owned from the prior earned purchase, with no duplicate purchase. Both battles used 阿萤, and all meta buildings remain zero. No injection, revive, fixture pre-unlock, replacement seed or retry was used.

Exact post-run saved bytes match:

- Depth 7: `ce0dec4c345ee692cbe9dff2791ca9f2f35c0a82a0ad40a6d957ac211691ac77`.
- Depth 8 / current save: `fa9a56393abf6f545f73be9166656661c2f989e0404167f92ee39bcb39339d35`.

Actual current save:
`C:/Users/wps/AppData/Local/Temp/lantern_strict_earned_7i5xq07l/users/earned/userdata/Godot/app_userdata/Lantern Keeper/lantern_profile.json`

## Depth 8 boss-stage evidence boundary

The actual result records `boss_seen=true` and `bosses_defeated=1`, establishing that the Boss was encountered and defeated. The existing sparse observations contain only one nonzero Boss-HP sample: game time 420.30, HP 3405.396, instance 165037478973. They do not record a phase number or individual skill events. Therefore the low-health third phase and every third-phase skill are **not independently verified by this batch**. Reaching/winning depth 8 is not a substitute for observed trigger coverage. The driver was not modified and no additional fixture or engine run was launched to fill this gap.

The unchanged limits remain external gameplay 150 seconds, internal driver 140 seconds, independent restart 45 seconds, batch 540 seconds, at most two attempts. Combined durations include two processes; simulation game times 418.9 and 443.1 seconds are not wall-frame performance. Any future natural defeat, technical failure or interrupted running ledger permanently stops the chain without retry.

Raw outcomes, offered decisions, observations, run/restart logs, exact saves and validators are preserved. This is automated headless fixed-60 rule-progression evidence for cumulative meadow depths 1–8, not full ten-depth/two-map completion, rendered FPS, human difficulty, visual approval or exhaustive Boss-skill coverage. No production files were changed by this batch.
