# Visual / combat polish handoff — 2026-11-17

Status: combat polish and reference HUD batch committed as `cc31177` after checks.
Visual fidelity is improved, not approved as identical to the target. Coordinator owns final
release packaging and final acceptance; no separate older playtest export is being promoted.

Latest steering: coordinator reported the user's stricter requirement for detail consistency.
All listed runtime files are now released to coordinator / PixelLab integration. This task
only owns the isolated effects-capture tool after handoff. Do not read this file as a lock.

**RELEASED TO COORDINATOR NOW: `game/night/lantern_keeper.gd`.** Existing uncommitted changes
in that file are this task's HUD `arts`/`awakened` data, per-character active fuel check,
upgrade `art_id`, awaken notice, `pause_on_focus_loss` export (scenario disables it), and
result flower-map `present`/snapshot calls. Preserve these while adding input/save handling.
Coordinator should commit that file; this task's final explicit commit list will exclude it.
No more writes to `lantern_keeper.gd` from this task.

Current highest visual target is the supplied clipboard image
`C:/Users/wps/AppData/Local/Temp/codex-clipboard-62a59766-bf0f-4a59-bb01-e32f82e9ce5a.png`.
This task owns strict runtime HUD layout in `ui/night/night_shell.*`, shader/flower sizes in
`game/bloom/*` and `game/night/night_world.*`, and runtime HUD art integration. Existing
approved-reference transparent HUD extraction is integrated; it contains UI ornament only,
never the gameplay background. Blood/XP/fuel, cooldown and charge use real model values.
Final export is deferred until stricter visual convergence; previous code checks remain valid
only for the earlier visual implementation.
Do not infer approval of fidelity from successful rule tests. Enemy identity now reads
`data.is_boss`; only eye/witch entries opt in, independently of atlas frame selection.

## Reference-to-runtime visual audit (not a claim of equivalence)

| Approved reference | Actual capture / coverage | Remaining visible differences |
|---|---|---|
| `01_combat_target.png` | `combat_reference_fixture.png` | Real engine at seed1117, Lv8, 1311 real flowering cells (32.0068%), 20 visible enemies. Transparent reference-derived brass HUD, broad leaf clumps, diagonal path, entry rays and additive feathered trail are integrated. Atlas silhouette, foliage placement and lighting still differ. Hero remains interim until PixelLab frame integration. Coordinator comparison still fails fidelity gates. |
| `02_light_bloom_loop.png` | `loop_polished.png` plus loop/timing tests | Correct circle / persistent flowers / narrow trail separation and edge-inward bloom timing. The sample is a captured instant, not a six-panel timing proof. Sparks and closure label still less ornate; no full-screen white flash was introduced. |
| `03_heroes_motion.png` | `awakening_polished.png`, hero timeline tests | Motion currently deforms single sprites. This is not the reviewed frame-by-frame character animation quality. PixelLab task owns final frame assets. Corrected Ah Ying sun is centred on player; no healing-lotus visual. |
| `04_awakenings.png` | Four-awakening capture and rule tests | Eight behaviours exist, but not all eight have final isolated visual acceptance captures. Rainbow chains are simple luminous lines; lantern summons need the stronger illustrated glow/link staging shown in the board. |
| `05_enemies_world.png` | Combat capture, enemy / constellation / pool tests | Enemy reveal, replacement art, lamps/crystals and gradual fog exist. Shield/scissors still share an atlas frame; coordinator/PixelLab will replace them. Need separate boss phase, constellation and dawn transition visual fixtures. |
| `06_ui_feedback.png` | `upgrade_polished.png`, `result_polished.png` | Cards now have large illustrations and rank diamonds, but frame material/spacing/shadows remain flatter than the board. Card flight was added after this capture and needs recapture. Result uses real coverage; it is not the same full-screen framed flower postcard. Village windows and chest presentation still need visual integration. |

Coordinator owns the comparison pipeline and fixed thresholds. Dynamic differences are
reported explicitly, never hidden by enlarged masks or relaxed thresholds. The art fixture is
not a natural playthrough; ordinary input scenario and gameplay captures are separate evidence.

## Ownership

This task owns current changes to `game/bloom/*`, `game/night/night_world.*`,
`core/data/night_content.*`, `core/data/night_session.gd`,
`entities/player/ah_ying/lantern_hero.*`, `entities/enemies/shadows/shadow_enemy.*`,
`entities/projectiles/glimmer_shot/*`, `entities/pickups/street_lamp/street_lamp.*`, `assets/vfx/bloom_burst.gd`,
`ui/night/*`, the new `ui/theme/hud_*.tres`, `assets/shaders/*`, `core/utils/night_icons.*`,
`stages/meadow/meadow_scenery.*`, new flower/prop/enemy/icon images and their import sidecars,
`tests/test_night_polish.*`, `tools/benchmark_night.gd`, both `tools/capture_*fixture.gd` and `tools/capture_polish.gd`, and
`tools/scenarios/night_ui.json`.

Other task's staged PixelLab/Pixminimax files, `assets/_source/pixellab`,
`docs/reviews/2026_11_17_asset_pack`, `tools/pixellab_asset_pack.py`, and
`docs/asset_licenses.md` are **not this task's files**. They will not be committed here.

No change to the release pipeline, project version, export presets, platform services or save
format in this batch. The coordinator can own those. Current source still reports 0.5.0;
that version string does not imply the visual changes are absent.

## Implemented

- Continuous ground shader driven by a linearly filtered bloom mask; circular world-distance
  lighting, broken soft golden rim, independently placed flower clumps, no visible tile squares.
- Loop damage remains immediate; flowers animate edge-to-centre after 0.06 seconds;
  0.06-second local simulation hit-stop, soft closure trail, closure marker, particle dissolution.
- Character walk / idle / cast / hurt deformation, smooth reveal and bat reveal stun;
  illustrated scenery, street lamps, cave crystals, clean enemy atlas and mipmapped assets.
- Eight awakenings: river cadence and homing / XP bonus; six breathing orbit flames;
  bell five-hit fuel gate; four cardinal returning stars; distinct multicolour prism chains;
  thorn slow and worm execution; damaging lantern links; outside-light dandelion targeting and
  doubled bloom radius.
- Per-character fuel / cooldown data, Ah Ying temporary radius boost and sun brightness,
  Hua Ling roots and global two-ring flower expansion, continuous Tong Hu dash and shooting
  tower, Xing Chuan sustained beam and 24 timed meteors over 8 seconds.
- Three-lamp constellation coverage / fill; shield knight inner-light protection;
  scissors trail cutting; gradual witch fog erosion, second-phase translucency and crystal stun.
- Illustrated HUD slots, rank diamonds, card flip/focus/select animation and card-to-HUD flight,
  framed bars, real run flower-map render and PNG saving. Accessory icons are being finalized.
- Lens offers restricted to levels 5/15/25; removed free upgrade on elite spawn.

## Evidence so far

- `tools/capture_effects_suite.py` now runs all eight awakenings and four hero ultimates in
  isolated user data. Latest successful report:
  `build/reports/effects_runs/20261117_211109_22692/report.json` (12 fresh PNGs, recorded
  SHA256 hashes, zero engine errors/warnings, actual user directory verified). The suite
  instantiates NightWorld directly, never awards profile progress or calls result settlement.
  Each case resets its seed, world, pools, field and actor state. It checks active world state,
  absence of pending upgrades, visual layers and on-screen projectile visibility.
- Visual inspection of this suite exposed root VFX below flowers and same-frame deferred
  pool disable overwriting activation. Coordinator fixed layer ordering and pool scheduling;
  successful recapture visibly shows three linked lamps and six orbiting flames, with the
  initial ultimate ring fading normally. The latest captures include integrated PixelLab actors.

- Latest `hud_validate.json`: zero errors/warnings; `hud_tests.json`: 52/52 tests at last
  completed run (coordinator/asset work may add further tests). Full `hud_smoke.json`: 59/59
  scenes passed; `hud_scenario.json`: real input assertions passed without diagnostics.
- New flora generation provenance: `flower_clumps_broad_generation.json`. Runtime uses
  `stages/meadow/flower_clumps_broad.png`; original atlas remains available for history.
- Fixed shader double sampling: CanvasItem fragment COLOR already includes texture colour;
  multiplying it by texture again had darkened UI and actors. Both shaders now use COLOR.
- Benchmark repeat evidence `benchmark_final.json`: 180 enemies/four awakenings on UHD630,
  means 8.53/8.67/10.70 ms, p95 13.26/12.89/17.16 ms, draw calls496/496/518. Not all samples
  meet 16.67ms; broad foliage and final animation integration need fresh profiling.

- `build/reports/visual_validate.json`: 0 errors, 0 warnings (rerun after final UI edits pending).
- `build/reports/visual_tests.json`: 30/30 tests passed, 0 failures; includes 7 new rule/timeline
  tests and the existing 180-enemy, both-map pool stress regression.
- `build/reports/visual_scenario.json`: six actual-input menu/movement/pause/active assertions
  passed, no runtime errors. Scenario alone disables focus-loss pause to prevent desktop
  automation from pausing it; player default remains enabled.
- `build/reports/benchmark_visual.log`: rendered OpenGL Compatibility on Intel UHD 630,
  uncapped / VSync off, 180 enemies and four awakenings, 240 samples: mean 8.42 ms,
  p95 12.624 ms, maximum 496 draw calls. This is a short debug benchmark, not an Android or
  Steam Deck certification. Repeat / export verification pending. Benchmark teardown was
  subsequently fixed to release model references before exit.
- In-engine fixture captures: `build/reports/combat_polished.png`, `loop_polished.png`,
  `awakening_polished.png`, `upgrade_polished.png`, `result_polished.png` and
  `flower_map_polished.png`. Fixture forced a victory for UI capture; it does not prove a
  natural full-run victory. Capture log records one actual geometric loop closure.

## Integration notes for PixelLab animation task

The hero currently uses `$Visuals/Sprite2D` with per-scene actor-flash material, `_rest_scale`
  normalizing to 130 px high, and `$Aura` with a circular shader. `step`, `cast_feedback`,
`hurt_feedback`, `apply_character`, `reset` must remain callable. Replacing Sprite2D with
AnimatedSprite2D requires adjusting typed references, hframes/frame normalization and tests.

Enemy `$Sprite2D` uses an eight-frame 4x2 `shadows_clean.png` atlas and local flash material.
`root_left`, `slow_factor`, reveal and pool reset must survive animation integration.
`NightWorld._draw` still draws orbit / summoned lantern art; do not accidentally cover it
with a new opaque terrain layer. Coordinator moved BloomField to z=-2 and scenery to z=-1;
Ground's relative z=-1 therefore puts it at -3. World effects at zero remain above flowers.

Existing staged changes belong to another thread. Final commit here will use an explicit path
list and `git commit --only`, never sweep the shared index.

## Remaining release gates owned by coordinator

Do not call this a Steam release solely because these tests pass. Still check long-run balance
and difficulty, real controller / Steam Deck play, English localization if shipping that locale,
Steamworks account / achievements / cloud / depot / store materials, AI asset disclosure and
final asset license registry. This task provides committed source and reproducible verification;
the coordinator owns the isolated EXE, unified release versioning and distribution packaging.
