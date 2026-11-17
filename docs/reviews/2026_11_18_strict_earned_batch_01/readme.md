# Strict earned meadow chain — first bounded batch

The first two natural earned attempts both won and passed independent restart/readback validation. The active ledger is `ready`, not complete. It is eligible for a later authorized batch from meadow depth 3 with seed 1119; no third attempt was started. The engine window was released after these two attempts.

Frozen source: `cca4deefa219392ba9c75681fb4ea1a5775775ee`. All seven controller/driver helper files matched committed bytes (normalizing only checkout CRLF/LF). The independent runtime snapshot was extracted from exact Git blobs. Import added/changed/removed no resource files, and the source manifest plus final save SHA were independently rechecked after the batch.

Active ledger for future resume:
`E:/code/huzz-game/LanternKeeper/build/strict_earned_chain/20261118_041809_6464/ledger.json`

The archived `ledger.json` here is a read-only batch-end snapshot, not the path to resume. Keep the original isolated source, profile and ledger in place. Do not create a new profile, rewrite this ledger's status, inject unlocks/currency or skip the preceding victory's real unlock.

| Attempt | Meadow depth | Seed | Hero | Outcome | Earned stardust | Earned shards | Run + readback wall seconds |
|---|---:|---:|---|---|---:|---:|---:|
| 1 | 1 | 1117 | 阿萤 / ah_ying | Victory | 195 | 5 | 136.852 |
| 2 | 2 | 1118 | 阿萤 / ah_ying | Victory | 240 | 6 | 143.175 |

After depth 1: runs/wins 1/1, 195 stardust, 5 shards, meadow depth 2. 花铃 cost 8 shards, so no purchase was attempted. After depth 2: runs/wins 2/2, 435 stardust, 11 naturally earned shards before the real purchase command. Buying 花铃 (`hua_ling`) cost 8, leaving 3; the unlocked character list is 阿萤 + 花铃. The tested battle character remained 阿萤. All meta buildings remain zero; meadow depth is 3 and crystal depth remains 1. The next run should keep the existing 阿萤 input policy.

Per-attempt save SHA-256 (exact `profile_after_run.json` bytes match):

- Depth 1: `70d98cfbbc598f77088f0d6f5164ff52c3c0c127e673b94b8b85a46d26fbf10a`.
- Depth 2 / current active save: `04346489f9b3f9d2b2d899125e287df8b6fe16c20d89e08caf72f7201291ded9`.

Current actual profile:
`C:/Users/wps/AppData/Local/Temp/lantern_strict_earned_7i5xq07l/users/earned/userdata/Godot/app_userdata/Lantern Keeper/lantern_profile.json`

Each game retains its result, offered choices/decisions, observations, raw log, options, exact post-run save, independent restart JSON/log and validator summary. No retry, revive, fixture pre-unlock or gifted progression was used. Timing policy remains 150 seconds external gameplay, 140 seconds inside the driver, 45 seconds independent restart, 540 seconds per execution batch, at most two attempts. Preparation/import is separate. Any future natural defeat or technical failure permanently ends this ledger; it may not be retried with a new seed.

The displayed game times 407.98 and 443.45 seconds are simulated game elapsed time, not real-time performance. This is headless fixed-60 rule progression using the established radius-105 automated policy, not rendered FPS, human difficulty or visual acceptance. It establishes only meadow depths 1–2, not the ten-depth objective or both maps. The source stays cca4dee even if a later unrelated result-layout candidate changes.
