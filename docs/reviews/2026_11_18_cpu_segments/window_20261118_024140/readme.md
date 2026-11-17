# CPU segmentation investigation

Frozen source: `4ae891ee2e76a0320d8e5b3a92f6f7a2839758c7`.

All preflight gates and nine rendered runs passed. No production changes or candidate optimizations.

| Variant | Mean frame ms (3-run range) | P95 ms (3-run range) | Observer mean ms |
|---|---:|---:|---:|
| baseline | 17.984 (17.802–18.153) | 31.374 (30.987–31.663) | 0.1119 |
| count_only | 19.293 (18.877–19.745) | 32.890 (32.112–33.481) | 0.1186 |
| timed | 19.342 (19.276–19.408) | 33.428 (33.191–33.675) | 0.1160 |

The P95 column averages the three independently computed P95 values; it is not a pooled P95.

| Inclusive segment | Mean ms per observed frame | Mean ms per physics step (normalization only) |
|---|---:|---:|
| game/night/night_world.gd::_physics_process | 5.7368 | 4.9379 |
| game/night/night_world.gd::_tick_enemies | 4.6010 | 3.9602 |
| entities/enemies/shadows/shadow_enemy.gd::tick | 3.4408 | 2.9616 |
| game/bloom/bloom_field.gd::_draw | 1.5883 | 1.3671 |
| components/world_mover/world_mover.gd::resolve_motion | 1.4161 | 1.2189 |
| game/night/night_world.gd::_draw | 1.0323 | 0.8885 |
| components/world_mover/world_mover.gd::native_move_and_collide | 0.7288 | 0.6273 |
| game/night/night_world.gd::_tick_weapons | 0.3336 | 0.2871 |
| game/night/night_world.gd::area_damage | 0.2981 | 0.2566 |
| game/night/night_world.gd::_tick_shots | 0.2958 | 0.2546 |
| game/night/night_world.gd::_tick_field | 0.1648 | 0.1418 |
| game/night/night_world.gd::shot_enemy_collision_loop | 0.1584 | 0.1364 |
| game/night/night_world.gd::nearest_enemy | 0.1531 | 0.1318 |
| game/bloom/bloom_field.gd::tick | 0.1304 | 0.1122 |
| entities/enemies/shadows/shadow_enemy.gd::_draw | 0.1288 | 0.1109 |
| entities/player/ah_ying/lantern_hero.gd::step | 0.0715 | 0.0616 |
| game/bloom/bloom_field.gd::illuminate | 0.0301 | 0.0259 |
| game/bloom/bloom_field.gd::_process | 0.0155 | 0.0133 |
| entities/projectiles/glimmer_shot/glimmer_shot.gd::tick | 0.0101 | 0.0087 |
| game/bloom/bloom_field.gd::native_mask_texture_update | 0.0049 | 0.0043 |
| game/night/night_world.gd::_tick_spawning | 0.0029 | 0.0025 |
| game/bloom/bloom_field.gd::erode | 0.0021 | 0.0018 |
| game/night/night_world.gd::_tick_character_effects | 0.0019 | 0.0016 |
| game/bloom/bloom_field.gd::nearest_flower | 0.0017 | 0.0015 |
| game/night/night_world.gd::_tick_glimmers | 0.0016 | 0.0014 |
| game/night/night_world.gd::_tick_events | 0.0016 | 0.0014 |
| components/world_mover/world_mover.gd::can_reach | 0.0005 | 0.0004 |
| game/bloom/bloom_field.gd::fill_polygon | 0.0002 | 0.0002 |

Caveats:

- Three independent runs per group; range and raw data retained; no significance claim.
- Inclusive elapsed wall time, not CPU busy time. Ancestor and descendant timings overlap. Exclusive self time not measured.
- Per-physics-step normalization of render callbacks is a ratio only, not a physics cost attribution.
- Instrumentation and observer costs retained; synthetic calibration is not subtracted.
- Fixed 180-enemy fixture, editor executable, ANGLE, Dummy audio, not release or mobile performance.
- CPU render timing and frame boundaries are not aligned for subtraction. GPU zero-only samples unavailable.

Raw results, exact command lines, screenshots, import/parse/behavior/calibration logs and frozen manifests are retained in this directory.
