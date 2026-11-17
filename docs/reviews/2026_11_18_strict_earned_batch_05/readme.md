# Strict earned meadow chain — final bounded batch

The existing chain resumed for exactly two attempts: depths 9 and 10, seeds 1125 and 1126. Both won and passed independent restart/readback validation. The original ledger is now **complete**, with **10 natural victories in 10 attempts**. No engine process remained after the batch; the engine window was released. Crystal battles have not started.

Frozen production source: `cca4deefa219392ba9c75681fb4ea1a5775775ee`. The existing source snapshot, controller and seven helpers were verified unchanged before and after execution. No import, replacement seed, retry, resource/unlock injection or revive was used. Both battles used 阿萤 / ah_ying; 花铃 remained owned from the earned depth-2 purchase, without a duplicate purchase.

| Depth | Seed | Earned stardust | Earned shards | Cumulative stardust / shards | Driver wall seconds | Run + restart wall seconds |
|---|---:|---:|---:|---|---:|---:|
| 9 | 1125 | 512 | 13 | 3226 / 73 | 103.446435 | 166.943 |
| 10 | 1126 | 572 | 14 | 3798 / 87 | 100.832237 | 155.23 |

Final state: runs/wins 10/10, meadow depth 10 (the cap), crystal depth 1, 3798 stardust, 87 shards, 643 total loops. All buildings remain rank zero. All discoveries, map bloom records and owned characters are retained. Independent readback confirmed the real menu can select crystal and the already-owned 花铃.

Final save SHA256: `8c87390cd906b01e67060741dfd65531cc96abbd28eda22d4ba17e3b8d33a9eb`.
Final ledger SHA256: `d99e2f06844778bc904dd38987011f1bc9024d8009ad390fdb1c0f4d2309d3d1`.

`final_profile.json` preserves the exact final saved bytes. `ledger.json` preserves the completed parent chain and must not be resumed or rewritten for another map. Previous batch archives remain unchanged; batch 01 contains the frozen helpers.

Original ledger: `E:/code/huzz-game/LanternKeeper/build/strict_earned_chain/20261118_041809_6464/ledger.json`
Original save: `C:/Users/wps/AppData/Local/Temp/lantern_strict_earned_7i5xq07l/users/earned/userdata/Godot/app_userdata/Lantern Keeper/lantern_profile.json`

The unchanged limits are gameplay process 150 seconds, internal driver 140 seconds, independent restart 45 seconds, batch 540 seconds and at most two attempts. Combined run/readback durations include separate processes and source checks; they are not individual process durations. Simulation times are not wall-frame performance.

Scope: automated headless fixed-60 progression through all ten meadow depths. This does not establish natural crystal completion, rendered FPS, human difficulty, visual approval or every Boss phase/skill trigger. The explicit phase/skill coverage limitation recorded in batch 04 remains unresolved by these victory records. No production files changed.
