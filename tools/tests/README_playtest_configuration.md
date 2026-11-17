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


## Observation-only spatial telemetry

The driver now adds a `telemetry` object to each existing 15-game-second progress
record. It includes hero/boss coordinates and distance, requested movement input,
circle center, sampled net displacement and traveled distance, collision flags,
wall/game elapsed intervals, current art/wick ranks, boss base speed and root/slow
state, nearest alive enemy distance, and alive targets inside the effective light
radius. The radius count is a candidate count, not hits or a per-weapon target
list; abilities have different targeting rules. Boss identity changes reset its
motion window so pooled actors do not create a fake long-distance movement.

The helper only accepts position/scalar value snapshots, not gameplay objects.
Observation does not assign combat state or call movement setters. Original
movement, input setters, skill selection, upgrade scoring, and finish behavior
are byte-for-byte unchanged. Frame-sampled path distance distinguishes returning
to the same point from standing still; collision counters are sampled flags,
not a count of distinct collision events.

```powershell
python -X utf8 -m unittest tools.tests.test_playtest_observation -v
```

Three isolated, no-gameplay helper tests and driver `--check-only` pass; project
lint is clean. The instrumented driver has not yet replayed the failed seeds.
Original four-case evidence is archived independently at
`docs/reviews/2026_11_17_extended_natural_qa/`: two victories (1218, 1220), two
external 150-second timeouts without terminal reports (1217, 1219). New diagnostic
runs must get a separate report directory and cannot replace these failures.


The first instrumented startup was rejected by strict diagnostics: Godot emits
mixed-type nullable ternary warnings only with the actual `--debug` runtime flags.
The helper now builds nullable fields through explicit dictionary assignments.
A fourth regression invokes `--headless --fixed-fps 60 --debug --verbose
--ignore-error-breaks`, reproduces those warnings before the fix, and is clean
afterward. The rejected startup remains separate from both original gameplay
failures and subsequent diagnostic replays.
