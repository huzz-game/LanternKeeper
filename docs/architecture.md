# 《守夜灯火 / Lantern Keeper》技术架构说明

## 1. 核心原则（Scene-First）
- **`.tscn` 为结构唯一真相**：所有节点树、碰撞体、资源引用、`[connection]` 同场景信号、Theme 与容器布局均在 `.tscn` / `.tres` 中定义。
- **代码只负责行为与数据**：运行时仅实例化预制好的 `PackedScene`（敌人、弹体、火种）并做对象池复用、状态填充与属性更新。
- **强类型 GDScript（Godot 4.7）**：全变量、参数、返回值显式类型注解；禁止对 `$Node` / `%Unique` / `get_node()` / `instantiate()` / `Dictionary` 取值使用 `:=`。

---

## 2. 目录职责

| 目录 | 用途 |
|---|---|
| `autoloads/` | 全局单例（禁止写 `class_name`）：`EventBus`, `Settings`, `SaveService`, `GameState`, `PlatformServices`, `AudioManager` |
| `core/data/` | 自定义 `Resource` 类（`CharacterData`, `EnemyData`, `WeaponData`, `UpgradeData`, `StageData`） |
| `core/pool/` | 树内驻留式对象池 `ObjectPool` |
| `core/utils/` | 确定性种子随机器 `SeededRng` 与纯数学公式 |
| `components/` | 可复用部件独立场景：`health/`, `hurtbox/`, `hitbox/`, `light_radius/`, `pickup_magnet/` |
| `entities/` | 玩家、敌人（`enemy_base.tscn` 继承体系）、弹体、拾取物 |
| `weapons/` | 武器场景与 `WeaponData` `.tres` |
| `upgrades/` | 升级赐福 `.tres` |
| `stages/` | 关卡地形与边界场景 + `StageData` `.tres` |
| `game/` | 局内组合根 `run.tscn`、`run.gd`、`wave_spawner.gd`、`run_camera.gd` |
| `ui/` | 无状态视图（HUD、升级三选一、暂停、结算、主菜单、虚拟摇杆）与 `ui/theme/main_theme.tres` |
| `assets/` | 共享音效（`assets/audio/sfx/`）等跨场景素材 |
| `tests/` | 单元测试（基于 `godot` skill 零依赖 `test_case.gd`） |

---

## 3. Autoload 清单与启动顺序

1. `EventBus` (`res://autoloads/event_bus.gd`) — 跨系统生命周期信号总线
2. `Settings` (`res://autoloads/settings.gd`) — `user://settings.cfg` 读写（音量、震屏、全屏、触屏摇杆开关）
3. `SaveService` (`res://autoloads/save_service.gd`) — 局外元进度 JSON 原子持久化
4. `GameState` (`res://autoloads/game_state.gd`) — 局内 `RunState` 与局外 `MetaProfile` 分离管理
5. `PlatformServices` (`res://autoloads/platform_services.gd`) — Steam / 激励广告 / 内购抽象层（降级空实现）
6. `AudioManager` (`res://autoloads/audio_manager.gd`) — SFX 播放池与总线路由

---

## 4. EventBus 信号契约（10 个全局生命周期信号）

| 信号名 | 参数 | 发送方 | 监听方 |
|---|---|---|---|
| `run_started` | `(seed_value: int)` | `GameState` | `Run`, `HUD` |
| `run_ended` | `(victory: bool, embers_earned: int)` | `GameState` | `Run`, `RunEndPanel` |
| `run_time_updated` | `(elapsed: float, target: float)` | `Run` | `HUD` |
| `player_health_changed` | `(current: int, maximum: int)` | `Player` | `HUD` |
| `player_fuel_changed` | `(current_fuel: float, max_fuel: float, effective_radius: float)` | `Player` | `HUD` |
| `xp_changed` | `(current_xp: int, required_xp: int, level: int)` | `GameState` | `HUD` |
| `player_leveled_up` | `(new_level: int, choices: Array[UpgradeData])` | `GameState` | `LevelUpPanel` |
| `upgrade_chosen` | `(upgrade: UpgradeData)` | `LevelUpPanel` | `Player` |
| `kill_recorded` | `(total_kills: int, world_pos: Vector2, xp_value: int, fuel_value: float)` | `GameState` | `HUD`, `Run` |
| `pause_toggled` | `(is_paused: bool)` | `Run` / `PauseMenu` | `PauseMenu`, `HUD` |

---

## 5. 2D 物理层与掩码矩阵（零警告）

| 层号 | Bit | 名称 | 占用者 (`collision_layer`) | 扫描者 (`collision_mask`) |
|---|---|---|---|---|
| 1 | `1` | `world` | `GraveyardStage/ArenaBoundary` (`StaticBody2D`: `layer=1, mask=0`) | `Player` (`mask=1`), `EnemyBase` (`mask=1`), `LanternBolt` (`mask=1`) |
| 2 | `2` | `player` | `Player` (`CharacterBody2D`: `layer=2, mask=1`), `Player/Hurtbox` (`Area2D`: `layer=2, mask=0`) | `EnemyBase/Hitbox` (`Area2D`: `layer=0, mask=2`) |
| 3 | `4` | `enemy` | `EnemyBase` (`CharacterBody2D`: `layer=4, mask=1`), `EnemyBase/Hurtbox` (`Area2D`: `layer=4, mask=0`) | `LanternBolt/Hitbox` (`layer=0, mask=4`), `LightRadius` (`layer=0, mask=4`) |
| 4 | `8` | `pickup` | `Ember` (`Area2D`: `layer=8, mask=0`) | `PickupMagnet` (`Area2D`: `layer=0, mask=8`) |

- 全部 4 层均有占用者与扫描者，`validate_project.py` 物理层检查无死层、无空掩码。

---

## 6. 树内驻留式对象池（In-Tree `ObjectPool`）

为彻底避免 `smoke_scenes.py` 中的 `orphan_nodes`、`node_growth` 及物理回调内 `remove_child` 报错：
1. `prewarm()` 时将节点通过 `container.add_child(node)` 永久留在场景树容器下，并立即调用 `_deactivate_node(node)`。
2. 回收 `release(node)` 时：
   - 设置 `visible = false`
   - 调用 `node.on_pool_released()`（内部用 `set_deferred` 关闭碰撞体 `disabled`、Area `monitoring` / `monitorable`）
   - 执行 `node.set_deferred(&"process_mode", Node.PROCESS_MODE_DISABLED)`
   - **不调用 `remove_child()` 或 `queue_free()`**
3. 取出 `acquire()` 时：
   - 恢复 `node.process_mode = Node.PROCESS_MODE_INHERIT`
   - 设置 `visible = true`
   - 调用 `node.on_pool_acquired()` 重置状态并延迟/恢复启用碰撞

---

## 7. 存档 JSON v1 格式（`user://save_v1.json`）

```json
{
  "version": 1,
  "total_soul_embers": 0,
  "runs_played": 0,
  "best_survival_time": 0.0,
  "ads_removed": false
}
```

- 写入：先写 `.tmp` 文件 → 备份现有文件为 `.bak` → `DirAccess.rename_absolute` 原子替换。
- 读取：若 `version > SAVE_VERSION`（如来自更高版本存档），拒绝加载并返回 `false`，保护数据不降级损坏。
- 严格禁止使用 `Resource` 或 `store_var(allow_objects=true)` 持久化用户存档。
