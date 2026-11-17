# Natural-night runner configuration

`tools/playtest_nights.py` accepts `--character`, `--map`, and an explicit
`--unlock-fixture`. The original Ah Ying/meadow fresh-profile path remains the
default. Non-default choices require the fixture flag. Every seed still receives
a fresh isolated user-data directory. Fixture setup checks that directory and
rejects an existing progressed profile before changing anything.

The fixture may only add the requested unlocked character, and for crystal set
wins/runs from zero to one to satisfy the existing map-unlock condition. These
synthetic counters are reported as fixture changes, never earned progress.
Selection uses the application's hero/map command path; run state, combat stats,
starting arts, upgrades, enemies, and outcomes are not adjusted by the fixture.

Prepared cases (depth one, standard mode, no buildings or automatic revives):

| Character | Map | Seed |
| --- | --- | --- |
| ah_ying | crystal | 1217 |
| hua_ling | meadow | 1218 |
| xing_chuan | crystal | 1219 |
| tong_hu | crystal | 1220 |

Example full-night command, only after the shared-source checkpoint is stable:

```powershell
$env:GODOT_BIN = "D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
python -X utf8 tools/playtest_nights.py --character ah_ying --map crystal --seeds 1217 --unlock-fixture
```

Short configuration regression:

```powershell
python -X utf8 -m unittest tools.tests.test_playtest_configuration -v
```

This makes a frozen source snapshot, imports it with a 120-second bound, then
starts the real application in separate isolated profiles. Each engine probe has
a 30-second bound and drains audio through the production quit path. Five test
methods cover the four requested configurations, the original default, and three
rejection cases. Initial stats and fixture diffs are checked. Configuration probes
emit `NIGHT_PLAYTEST_CONFIG_RESULT` only; the natural-result parser cannot accept
them as completed nights. These probes provide no full-night, difficulty,
rendered-performance, hardware-input, or visual-approval evidence.

Evidence: `build/reports/qa_runner_configuration_20261117/`. The initial suite
passed all five methods in 94.719 seconds, with no engine diagnostics in successful
or expected-rejection runs. Long natural-night runs are a separate scheduled step.
