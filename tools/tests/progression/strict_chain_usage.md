# Strict earned meadow ten-depth chain

Preparation only until an exclusive engine window and final production revision are explicitly assigned. Do not run alongside release performance measurements or other engine jobs. The tool does not launch Godot unless `--execute` is supplied.

Use `strict_chain.py` for the single-attempt-per-depth chain. The older `verify_progression.py` remains unchanged for its existing fixture/bounded QA uses; its ledgers are deliberately rejected by the strict controller.

```powershell
# Offline plan: starts no engine, creates no snapshot or save.
python -X utf8 tools/tests/progression/strict_chain.py --commit <final-approved-commit>

# Only after a real exclusive-window assignment:
$env:GODOT_BIN = 'D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
python -X utf8 tools/tests/progression/strict_chain.py --commit <final-approved-commit> --runs 2 --execute

# Later bounded batches reuse exactly the emitted strict-chain ledger:
python -X utf8 tools/tests/progression/strict_chain.py --resume <absolute-ledger.json> --runs 2 --execute
```

The selected commit must include this controller and match the currently executed QA helper versions. Runtime resources are read directly from committed Git blobs into a new external temporary snapshot; current working-tree edits, prior evidence and existing player profiles are not copied. Full blob hashes and snapshot manifests are recorded. The first game process must load an actually fresh profile; the existing driver validates that condition and refuses injected progress.

Each batch attempts at most two games. Depths must be exactly 1 through 10: each next depth is the preceding real victory's saved unlock, with the whole profile read back in an independent process. Seeds follow the original public policy, base 1117 plus attempt index. No replacement seeds, retries, pre-unlocks, gifted currency/stats or revives are used.

Natural defeat still settles, saves and undergoes independent readback, then permanently stops the chain. Technical failure also permanently stops it. A durable `running` marker is written before gameplay so a crash/interruption cannot silently resume as if that attempt never happened. Only status `ready` resumes; `complete`, `stopped_defeat`, `stopped_technical`, `preparing` and `running` are refused. Preserve the ledger and every attempt's original report/log after failure; do not edit status to continue.

Unchanged boundaries: 150 seconds externally for a gameplay process, 140 seconds internally in the existing driver, 45 seconds for independent readback, and at most 540 seconds for an execution batch. Initial committed-source extraction/import/parse preparation is separate. A batch with fewer than 195 seconds remaining does not start another attempt or shorten its limits. An existing ready chain can continue in a new bounded batch after a budget stop.

The inherited input policy is radius-105 circular movement with existing near-enemy avoidance, actual offered upgrades and existing skill commands. The existing earned purchase behavior remains: buy **花铃 (`hua_ling`)** only through the real application command when naturally earned shards suffice, record the actual purchase/cost, and continue playing **阿萤 (`ah_ying`)**. This is not a gift or a character switch for the next battle.

Validation status: Python offline tests cover early stop, interruption, exact depth history, ten-victory completion, budget limits, unchanged-save checks, no-engine default and exact Git-snapshot provenance. No new Godot chain has been run. These headless fixed-60 progression tests, when eventually authorized, are not rendered performance or visual acceptance evidence.

## Scope and later crystal-cavern stage

This controller covers only a fresh-save **meadow depths 1–10** chain. It does not cover both maps or establish 20-depth completion. The current real application allows selecting `crystal` once `NightProfile.wins > 0`; its depth progression is stored separately.

After a successful meadow chain, preserve its completed ledger, exact source manifest, final save bytes/hash and independent readback. A later, separately authorized crystal-stage controller should adopt exactly that earned save with an explicit parent-ledger/hash link, use the real map-selection command, and start at the actually saved crystal depth (normally 1 after meadow-only play). It must retain earned currencies, purchases and all other profile state, require each next crystal depth to be unlocked by the preceding crystal victory, and apply the same no-retry/stop-on-failure policy. It must not reset the save, inject unlocks, reopen the completed meadow ledger or silently call this wrapper with another map. Independent restart checks should verify both maps' depth fields and unchanged prior meadow progress. No crystal-stage implementation or engine run is included in this change.
