# Earned crystal child chain — terminal fourth batch

Depth 7 / seed 1133 won naturally and passed full settlement plus independent restart/readback. It earned 239 stardust and 11 shards (game time 440.43 seconds; driver wall time 122.654777 seconds; combined run/readback 168.607 seconds).

Depth 8 / seed 1134 hit the existing **150-second external wall timeout**. The process tree was terminated; the entry elapsed time is 150.055 seconds and its error is `RuntimeError: QA wall timeout; process tree terminated`. No result.json, normal terminal/settlement record or independent restart exists for this attempt. These absent artifacts were not fabricated. Ledger `victory=false` is the default technical-failure flag, not evidence of a natural defeat.

The original child chain is permanently **stopped_technical**: eight attempts, seven verified natural victories. It cannot resume depth 8 or 9, change seed, silently extend the timeout, or be replaced to conceal this failure. No retry or further engine run was made; engine processes were confirmed absent and the window was released before archiving.

The exact live save remains the verified depth-7 saved bytes: runs/wins 17/17, 5587 stardust, 143 shards, crystal depth 8, meadow depth 10, all prior earned purchases/buildings/discoveries retained. Its counters do not include the unsettled eighth attempt.

Save SHA256: `56ad0fe5a8fbf0cc1c4b36d520129c05b62cfdac1f47c5c70298b9478ebd6121`.
Ledger SHA256: `2988b47d2ecc7b15e5730c0b12717c46d8c0f76252f521f26d9fbcd1cecb388a`.

Frozen production `cca4deefa219392ba9c75681fb4ea1a5775775ee`, QA `5d1528f`, parent ledger/save, original helpers and child source manifests were verified unchanged. The independent Boss candidate was not loaded. Earlier batch archives remain unchanged.

## Complete log facts and limits

The last complete progress record is game time 435.32, driver wall 122.436909, Boss HP 0 and player HP 100. The last complete event is an upgrade at game time 439.22. There is no normal terminal record, so neither natural victory nor natural defeat is verified. Boss HP 0 in one observation is not a replacement for a completed/settled victory and does not establish third-phase skill coverage.

An initial live message misread a tool-display excerpt as the raw log tail (400.58 / apparent truncation). Full-file parsing corrected that message: the actual raw final line is complete at 439.22. The raw file is preserved unchanged; `depth8_complete_events.json` indexes every complete NIGHT_PLAYTEST_EVENT by its original line number. This correction does not change the technical timeout classification.

This archive includes both actual case folders, exact stopped ledger/save, manifests, and complete failure evidence. Detailed offline timing/soft-lock analysis is a separate follow-up. No claim is made about a diagnosed root cause, stable FPS, CPU bottleneck, all Boss phases/skills, visual approval or completed crystal ten-depth progression.
