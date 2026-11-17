# Earned crystal child chain

This separate QA tool continues the exact completed meadow parent save. It does not alter the seven original helpers, parent snapshot, ledger, save or archived evidence. Production stays at `cca4deefa219392ba9c75681fb4ea1a5775775ee`; the four new QA files have a separate manifest. Fixed crystal seeds are **1127–1136**.

Offline preparation (no Godot):

```powershell
python -X utf8 -m unittest discover -s tools/tests/crystal_progression -p test_crystal_chain.py -v
python -X utf8 .agents/skills/godot/scripts/debug/lint_project.py . --path tools/tests/crystal_progression --pretty
python -X utf8 tools/tests/crystal_progression/crystal_chain.py --prepare-offline
```

Preparation is one-time and refuses an existing child directory. It verifies pinned parent hashes, copies exact committed production blobs into a separate temporary workspace, records production/QA/combined input manifests, and copies the complete parent save byte for byte. State is `prepared`, not ready or passed. The canonical child ledger is `build/crystal_earned_chain/20261118_041809_6464/ledger.json`. Do not delete or recreate a stopped ledger.

Only in a later explicitly assigned engine window:

```powershell
$env:GODOT_BIN='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
python -u -X utf8 tools/tests/crystal_progression/crystal_chain.py --resume build/crystal_earned_chain/20261118_041809_6464/ledger.json --runs 2 --execute
```

The first execution performs bounded import (120 s) and driver parse (30 s), records permitted import metadata, then runs at most two natural attempts. Without `--execute`, resume only prints the plan. Failed or interrupted import is terminal. No engine parse, runtime/scene validation or real menu success is claimed by offline tests; script UID generation must wait for that import (no fabricated UID).

The driver inherits the original movement, avoidance, offered-upgrade and skill policy from the frozen `playtest_nights.gd`. It selects crystal through the application map command, selects depth through the real depth command, uses 阿萤, and never purchases, revives or injects profile fields. Menu refusal or unexpected depth is a technical failure, never repaired by filling data. The final art and awakened inventories are observed to validate discovery persistence.

Each result must preserve the complete loaded payload at battle start. All persistent fields are checked against natural settlement, including the global parent baseline (10 runs/10 wins), crystal-only depth advancement, meadow bloom preservation, discoveries, owned characters and buildings. Separate restart checks the full saved payload and real crystal/花铃 menu selection. The current save hash, parent hashes, original helpers, new QA hashes, source manifest and prior successful reports are rechecked before further attempts.

Gameplay process limit 150 s; internal driver limit 140 s; independent restart 45 s; batch 540 s; at most two attempts. Natural defeat, technical failure and an interrupted `running` marker prohibit continuation. Completing crystal depth 10 caps both map depths at 10 and global counters at 20 runs/20 wins if all attempts succeed; it never requests depth 11. The parent chain is never resumed.

Offline unit reports use synthetic payloads solely to test validators and state transitions; they are not natural play evidence. Crystal gameplay, Boss phase/skill coverage, performance and visual acceptance remain unverified until their separate authorized runs.
