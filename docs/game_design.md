# 《守夜灯火 / Lantern Keeper》玩法与数值设计（M0–M1）

## 1. 核心差异化机制：灯火（Light = Sight = Range = Damage = Resource）

守夜人手持一盏在黑暗中逐渐燃尽的提灯。**光照半径同时决定视野、自动武器索敌射程，以及光暗易伤差。**

### 1.1 灯火燃料与有效半径公式
- 燃料区间：`current_fuel` ∈ `[0.0, max_fuel]`（M1 玩家初始 `max_fuel = 100.0`，初始满燃料）。
- 自然衰减：每秒消耗 `fuel_decay_per_sec * decay_multiplier`（基础 `1.8 / s`，`decay_multiplier` 下限钳制在 `0.25`）。
- 有效光照半径（`LightRadius`）：
  $$\text{effective\_radius} = \text{lerpf}(\text{min\_radius},\ \max(\text{min\_radius},\ \text{base\_radius} \times \text{radius\_multiplier}),\ \text{clampf}(\text{current\_fuel} / \text{max\_fuel},\ 0.0,\ 1.0))$$
  - M1 默认值：`min_radius = 90.0` px，`base_radius = 220.0` px，`radius_multiplier = 1.0`。
  - 燃料为 `0` 时提灯不会彻底熄灭（保留 `90 px` 微光底线，避免玩家纯黑卡死，但极度压缩索敌与易伤优势）。

### 1.2 光照与战斗的强绑定
1. **视野**：关卡配置 `CanvasModulate`（`Color(0.10, 0.11, 0.17, 1.0)`），`Player/LightRadius` 内含 `PointLight2D` 与 `RingLine: Line2D`，视觉范围随 `effective_radius` 缩放。
2. **索敌边界**：主武器 `LanternBoltWeapon` 仅锁定距离玩家 `<= effective_radius` 的存活敌人。
3. **明暗易伤差**：
   - `LightRadius`（`Area2D`，扫描 `enemy` 层）实时追踪光照圈内敌人。
   - 圈内敌人 `set_lit(true)`：`Hurtbox.damage_multiplier = 1.25`（受到 **125%** 伤害）且视觉高亮。
   - 圈外敌人 `set_lit(false)`：`Hurtbox.damage_multiplier = 0.50`（伤害 **减半**）且视觉暗淡。
4. **双用途掉落物：火种（`Ember`）**：
   - 击杀敌人掉落火种，被 `PickupMagnet` 吸附并拾取后，同时提供 `xp_value` 经验与 `fuel_value` 灯油。
   - 若拾取时灯油溢出 `max_fuel`，每溢出 `5.0` 点（至少 `1` 点当次溢出即累计 `1`）计入局内 `bonus_soul_embers`（结算转化为永久灵魂火种）。
5. **三选一赐福与重铸**：
   - 每级所需经验：`xp_for_level(level) = maxi(1, 15 + (level - 1) * 12)`。
   - 升级时按局内确定性种子 `SeededRng` 加权无放回抽取 3 项赐福；每局每级默认提供 1 次免费重铸机会，后续可对接手机端激励视频额外重铸。

---

## 2. M1 敌人数值表

| 敌人 ID | 名称 | 血量 | 移速 (px/s) | 接触伤害 | 经验值 | 燃料回复 | 波次权重 | 特性描述 |
|---|---|---|---|---|---|---|---|---|
| `slime` | 幽暗史莱姆 | `24` | `58.0` | `10` | `5` | `6.0` | 高（前期主力） | 稳步逼近，数量多，适合聚怪进光圈 |
| `shadow_bat` | 影翼蝙蝠 | `16` | `108.0` | `8` | `7` | `9.0` | 30s 后解锁并递增 | 移速快、血量低，考验灯火半径与走位 |

> 随时间缩放：波次生成器按存活时间逐步缩短刷怪间隔（`1.35s -> 0.40s`），每分钟小幅提升敌人血量倍率（`1.0 + floor(t / 60.0) * 0.25`）。一局 M1 胜利时间：`180.0s`（3 分钟灰盒验证局）。

---

## 3. M1 五项升级赐福（`.tres` 数据驱动）

| ID | 名称 | 权重 | 效果字段 (`stat_key`) | 单级增量 (`stat_delta`) | 瞬时效果 |
|---|---|---|---|---|---|
| `lantern_wick` | 灯芯扩燃 | `1.0` | `radius_multiplier` | `+0.20` | 立即恢复 `10.0` 灯油 |
| `oil_flask` | 秘制灯油 | `1.0` | `decay_multiplier` | `-0.18` | 立即恢复 `40.0` 灯油 |
| `searing_bolt` | 炽焰弹 | `1.0` | `damage_bonus` | `+6.0` | — |
| `rapid_chant` | 疾速咏唱 | `1.0` | `attack_speed_bonus` | `+0.18` | — |
| `fleet_boots` | 守夜步履 | `1.0` | `move_speed_multiplier` | `+0.15` | 拾取半径同步 `+25%` |

---

## 4. 商业化与平台差异切分

| 平台 | 商业模式 | M1 预留接口（`PlatformServices`） |
|---|---|---|
| **Steam (PC)** | 买断制（无广告、无内购） | `is_steam_available()`、`unlock_achievement(id)`，空实现降级 |
| **海外移动端 (Google Play / App Store / TapTap 国际)** | 免费下载 + 激励视频 + 去广告内购 | 3 个激励广告位预留：`revive_full_fuel`（满灯油复活）、`double_run_embers`（局末灵魂火种翻倍）、`reroll_upgrades`（额外重铸）；`ads_removed` 开关 |
| **TapTap 国内（无版号阶段）** | 免费测试 / 预约 | 不接入商业化广告与充值弹窗 |
