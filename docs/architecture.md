# 《守夜灯火 / Lantern Keeper》技术架构说明（M0–M2）

## 1. 核心原则（Scene-First）
- **`.tscn` 为结构唯一真相**：所有 29 个 `.tscn` 场景的节点树、碰撞体、资源引用、`[connection]` 同场景信号、Theme 与容器布局均在 `.tscn` / `.tres` 中定义。
- **代码只负责行为与数据**：运行时仅通过树内驻留式对象池 `ObjectPool` 激活/回收预制好的 `PackedScene`（4 类敌人、光弹、火种、圣物宝箱），无任何 `_ready()` 动态拼装静态节点。
- **强类型 GDScript（Godot 4.7）**：全变量、参数、返回值显式类型注解；禁止对 `$Node` / `%Unique` / `get_node()` / `instantiate()` / `Dictionary` 取值使用 `:=`。

---

## 2. 目录结构与模块清单

| 目录 | 关键文件与职责 |
|---|---|
| `autoloads/` | `EventBus`, `Settings`, `SaveService`, `GameState`, `PlatformServices`, `AudioManager` (`audio_manager.tscn`) |
| `core/data/` | `CharacterData`, `EnemyData`, `WeaponData`, `UpgradeData`, `StageData`, `MetaTalentData` |
| `core/pool/` | `ObjectPool`（树内驻留式对象池） |
| `core/utils/` | `SeededRng`（确定性子种子派生、加权随机、经验与光照半径纯函数） |
| `components/` | `health.tscn`, `hurtbox.tscn`（含明暗倍率与护甲减伤）, `hitbox.tscn`, `light_radius.tscn`（含燃灯过载）, `pickup_magnet.tscn` |
| `entities/player/` | `player.tscn`（挂载 3 把武器组件）+ 3 名角色配置 `player_data.tres`, `char_pyromancer.tres`, `char_templar.tres` |
| `entities/enemies/` | 基类 `enemy_base.tscn` 及继承场景：`slime.tscn`, `shadow_bat.tscn`, `gloom_wisp.tscn`, `dusk_colossus.tscn` |
| `entities/projectiles/` | `lantern_bolt.tscn` |
| `entities/pickups/` | `ember/ember.tscn`（双用途火种）、`chest/relic_chest.tscn`（Boss 掉落圣物宝箱） |
| `weapons/` | `lantern_bolt_weapon.tscn`, `cinder_orbit_weapon.tscn`（4 刃预置节点）, `sanctuary_nova_weapon.tscn`（光圈脉冲） |
| `upgrades/` | 10 个局内升级 `.tres` + `upgrades/meta/` 下 4 个局外永久天赋 `.tres` |
| `stages/` | `graveyard/graveyard_stage.tscn` + `abyssal_ruins/abyssal_ruins_stage.tscn` |
| `game/` | `run.tscn`（集成双关卡切换、7 个对象池、波次导演 `WaveSpawner`、震屏相机 `RunCamera` 与全部 UI 叠加层） |
| `ui/` | `main_menu.tscn`, `character_select.tscn`, `meta_shop.tscn`, `hud.tscn`, `level_up_panel.tscn`, `pause_menu.tscn`, `run_end_panel.tscn`, `virtual_joystick.tscn` |

---

## 3. EventBus 信号契约（共 14 个跨系统信号，严格 < 15 上限）

| 信号名 | 参数 | 用途 |
|---|---|---|
| `run_started` | `(seed_value: int)` | 局内初始化与 HUD 重置 |
| `run_ended` | `(victory: bool, embers_earned: int)` | 呼出结算面板 |
| `run_time_updated` | `(elapsed: float, target: float)` | HUD 倒计时刷新 |
| `player_health_changed` | `(current: int, maximum: int)` | 生命条刷新 |
| `player_fuel_changed` | `(current_fuel: float, max_fuel: float, effective_radius: float)` | 灯油条与光圈半径数值刷新 |
| `xp_changed` | `(current_xp: int, required_xp: int, level: int)` | 经验条与等级刷新 |
| `player_leveled_up` | `(new_level: int, choices: Array[UpgradeData])` | 呼出三选一升级面板 |
| `upgrade_chosen` | `(upgrade: UpgradeData)` | 同步玩家与武器属性 |
| `kill_recorded` | `(total_kills: int, world_pos: Vector2, xp_value: int, fuel_value: float)` | 击杀计数刷新 |
| `pause_toggled` | `(is_paused: bool)` | 暂停状态广播 |
| `boss_spawned` | `(boss_name: String, max_hp: int)` | 显示 HUD 顶部首领血条 |
| `boss_health_changed` | `(current_hp: int, max_hp: int)` | 更新/隐藏首领血条 |
| `weapon_evolved` | `(weapon_id: StringName, evolved_name: String)` | 触发超武质变并刷新 HUD 武装栏 |
| `player_revived` | `()` | 激励复活后恢复玩家满血满灯油并清场 |

---

## 4. 存档 JSON v1 扩展字段（向后兼容）

```json
{
  "version": 1,
  "total_soul_embers": 0,
  "runs_played": 0,
  "best_survival_time": 0.0,
  "ads_removed": false,
  "meta_talents": {
    "meta_radiance": 1,
    "meta_vitality": 0
  },
  "unlocked_characters": ["keeper", "pyromancer"],
  "selected_character_id": "keeper",
  "selected_stage_id": "graveyard"
}
```

---

## 7. 通用战斗锚点、双碰撞体、弹道穿透与 UI 同源对齐架构

### 7.1 双碰撞体严格分离（脚底移动碰撞 vs 躯干受击碰撞）
- **移动碰撞体（`WorldMover`）**：锚定在角色脚底 `position`，采用小半径地面圆形，只负责与岩石、树干、边界平滑滑动。
- **受击碰撞体（`HurtboxCenter` / 躯干胶囊）**：位于 `LanternHero.get_hurtbox_center_world()`（覆盖脚踝至胸口/头部可视身躯），所有敌方弹幕与近战命中必须与该受击胶囊检测，杜绝 2.5D 透视下“子弹视觉穿胸却漏判”的问题。

### 7.2 实体与武器关键帧锚点（`WeaponAnchor` / `CastAnchor` / `BodyCenter`）
- **玩家武器锚点**：`LanternHero` 内置静态 `WeaponAnchor` / `BodyCenter` / `HurtboxCenter` 节点，按角色与当前动画帧关键帧坐标实时同步，并自动随 `visual.flip_h` 镜像。
  - 发射型/回收型技能（流萤点星、萤弹、光棱、灯桩、星絮、回旋星去程与返程）统一走 `get_weapon_anchor_world()`（阿萤即手提灯笼中心）；
  - 环绕/护身型技能（环火/日轮、光脉、护盾）统一走 `get_body_center_world()`。
- **怪物施法锚点**：`ShadowEnemy.get_cast_anchor_world()` 按 `256×256` 精灵像素坐标精确换算并随翻转镜像（如《夜魇·大眼睛》对齐正瞳孔中心、《夜魇·织雾婆》对齐星月织雾法杖顶端星晶），用于施法光环与敌方弹幕起手位置。

### 7.3 弹道三类命中与穿透契约
1. **非穿透弹道（`pierce_left == 0`）**：命中首个敌人立刻销毁并触发受击火花与反馈。
2. **有限穿透弹道（`pierce_left > 0`）**：每穿透一名敌人递减次数，次数耗尽立刻销毁。
3. **永久穿透/环绕/回旋型技能（如 `orbit` 环火/日轮、`star` 回旋星）**：每帧做连续真实碰撞检测 + 单目标独立受击冷却（ICD），绝不绑定在技能冷却周期上做一次性假判定。

### 7.4 玩家独立受击反馈与 UI 同源零偏移组件
- **玩家受击反馈（区别于怪物纯白闪白）**：真实扣血触发全屏边缘红晕脉冲（`HurtVignette` / `hud_hurt_vignette.gdshader`）+ 角色暖红闪痛与柔和无敌闪烁；护盾全额吸收触发冷银蓝边缘脉冲。
- **头顶血条（`vfx_overhead_hp.gdshader`）**：取消突兀黑线刻度，同一根圆角柱内按 `max(max_hp, hp + shield)` 显示「左侧红血 + 右侧灰白护盾」。
- **右下角角色能量槽（`ui/hud/energy_gauge/character_energy_gauge.tscn`）**：底槽、分割刻度、充能液体、主动/终结技徽章由同一套参数化 SDF（`vfx_character_energy_gauge.gdshader`）同源绘制，物理保证 0 像素偏移，并按角色 ID 自动切换不同槽型（阿萤 3 格暖金、花铃 4 瓣青玉、星川 3 晶冰蓝、铜壶连续熔炉）。
- **场景圣物与道具（`entities/pickups/catalyst/catalyst_chest.tscn`）**：使用 PixelLab 逐帧浮空圣物动画（【遗落古灯】）+ 柔光加法光晕与上升星尘粒子，禁止裸 `Polygon2D` 光柱与 `draw_arc` 防御弧线。
