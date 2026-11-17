# Strict earned meadow chain — third bounded batch

The same ready chain resumed for exactly two natural attempts: meadow depths 5 and 6, seeds 1121 and 1122. Both were real victories and passed independent process restart/readback validation. The ledger remains `ready`, with six wins in six attempts; **the ten-depth chain is not complete**. The next authorized continuation is depth 7, seed 1123. No seventh attempt was started. The engine window was released immediately after the batch.

Production is still the existing `cca4deefa219392ba9c75681fb4ea1a5775775ee` snapshot. No controller, driver, source resource or profile was replaced; no reimport or chain reconstruction occurred. Later main-branch UI work and the mask candidate were not mixed in. Pre/post source and final-save checks passed. Earlier batch archives remain unchanged; frozen helpers are preserved in batch 01.

Active ledger (the only continuation path):
`E:/code/huzz-game/LanternKeeper/build/strict_earned_chain/20261118_041809_6464/ledger.json`

The ledger copied into this directory is read-only historical evidence, not a replacement active ledger.

| Depth | Seed | Hero | Earned stardust | Earned shards | Cumulative stardust / shards | Driver wall seconds | Combined run + restart wall seconds |
|---|---:|---|---:|---:|---|---:|---:|
| 5 | 1121 | 阿萤 / ah_ying | 350 | 9 | 1373 / 27 | 97.780555 | 154.318 |
| 6 | 1122 | 阿萤 / ah_ying | 397 | 10 | 1770 / 37 | 96.830009 | 142.872 |

The final state is runs/wins 6/6, meadow depth 7, crystal depth 1, 1770 stardust and 37 shards. 花铃 remains owned from the earlier real earned purchase; neither game attempted to buy it again or switched away from 阿萤. All meta buildings remain zero. No gifted progression, pre-unlock, revive, replacement seed or retry was used.

Exact saved bytes (`profile_after_run.json`) match:

- After depth 5: `6291edcb82c11cb704e9be31295b7c33ca51e71623e3c6ed1b71d30887e3826b`.
- After depth 6 / current save: `bd68e8cbb5f64cd9daf1290fce9d8c711548a65f77f1e04f19d53952568da8fd`.

Current actual save:
`C:/Users/wps/AppData/Local/Temp/lantern_strict_earned_7i5xq07l/users/earned/userdata/Godot/app_userdata/Lantern Keeper/lantern_profile.json`

Timing policy is unchanged: gameplay process cap 150 seconds, internal driver cap 140 seconds, independent restart cap 45 seconds, execution batch cap 540 seconds and at most two attempts. The 154.318-second combined figure includes both processes, startup/shutdown and transition/readback checks; it is not a single gameplay process duration. The unchanged runner separately enforces the 150/45 process limits, and both driver wall readings are below 140 seconds. Simulation times 413.45 and 420.7 seconds are not performance measurements.

All raw game decisions/observations, logs, exact saved files and independent restart records are preserved. These headless fixed-60 automated tests establish cumulative meadow depths 1–6 only, not full ten-depth or two-map completion, rendered FPS, human difficulty or visual acceptance. Any future natural defeat, technical failure or interrupted running state must permanently stop the ledger. No production files were changed by this batch.
