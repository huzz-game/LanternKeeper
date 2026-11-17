# Crystal child chain: offline preparation only

Tool commit `5d1528f` implements the independent scheduler, driver and complete-payload validator. All 21 offline boundary tests passed; targeted lint scanned the new GDScript and reported zero errors/warnings. No Godot process was invoked by this preparation or its tests. Mocked import failures are unit tests, not engine evidence.

The actual child ledger is `build/crystal_earned_chain/20261118_041809_6464/ledger.json`. It is **prepared**, with zero attempts and `import_verified=false`. This archived ledger is historical evidence, not the resume target. Seeds are fixed to 1127–1136. First engine execution is explicitly deferred to the coordinator's next crystal window.

The exact parent saved bytes were copied to a separate child user directory. SHA256 remains `8c87390cd906b01e67060741dfd65531cc96abbd28eda22d4ba17e3b8d33a9eb`. Every production input comes from the original `cca4deefa219392ba9c75681fb4ea1a5775775ee` commit and matches the parent's original input manifest. Four new QA files are additive and separately hashed; they do not overwrite original files. Their snapshot and working bytes match the committed Git blobs.

The parent ledger/save, original snapshot and seven helpers were reverified unchanged after preparation. Full parent progress remains intact: runs/wins 10/10, 3798 stardust, 87 shards, meadow depth 10, crystal depth 1, owned 阿萤/花铃, all discoveries/buildings/bloom/loop data.

Godot import, GDScript engine parsing, engine-generated UID, runtime/scene validation and actual crystal gameplay remain **pending**. This archive establishes offline tool boundaries and provenance only. No crystal win, Boss phase/skill coverage, rendered performance or visual approval is claimed. See the tool readme for the explicit later execution command and strict stop rules.
