# 14 · 工程映射、迁移与里程碑

> **本章要点**
> - 现有工程底座（对象池、存档、平台层、设置、验证流程）**全部保留**；改的是玩法层、命名与全部 UI/美术。
> - 下一个里程碑 **M5 垂直切片**：1 角色（阿萤）+ 1 地图 + 花开/圈光/黎明 + 4 灯术 + 按 UI 稿重做的 4 个核心画面。
> - §5 是待你拍板的问题。

---

## 1. 保留 / 修改 / 删除

| 模块 | 现状 | 处理 |
|---|---|---|
| `core/pool/object_pool.gd` | 已验证零泄漏 | **保留** |
| `autoloads/save_service.gd` | 原子写入 + 版本迁移 | **保留**，版本 +1，加迁移 |
| `autoloads/platform_services.gd` | 渠道封装 | **保留** |
| `autoloads/settings.gd` / 设置界面 | 完整 | 保留逻辑，UI 按第 11 章 §9 重做 |
| `autoloads/audio_manager.gd` | 双 BGM + SFX 池 | 保留；BGM 需按新基调重新生成（温暖夜曲） |
| `components/light_radius` | 灯油 → 半径 | **改造**为 `LightSource`：灯火/光域/亮度/光照系数 |
| `components/health / hurtbox / hitbox` | 可用 | 保留；`hurtbox.damage_multiplier` 改由光照系数驱动 |
| `components/pickup_magnet` | 独立磁铁半径 | **删除**，拾取范围 = 光域 |
| `game/run.tscn` / `run.gd` | 组合根 | 保留结构；新增 `BloomField`、`TrailRecorder`、`DawnClock` 子节点 |
| `game/wave_spawner.gd` | 按时间刷怪 | 改为按**黎明进度**推进 |
| `weapons/*` | 4 把武器 | 改名并调整：光弹→萤弹、环刃→环火、新星→光脉、十字→回旋星 |
| `entities/enemies/*` | 6 种 | 按第 7 章重做；`EnemyData` 增加 `silhouette_texture`、`behavior` |
| `entities/pickups/brazier` | 圣火盆 | 改为**街灯** |
| `entities/pickups/ember` | 火种 | 改名**萤火** `glimmer` |
| 全部 UI 场景 | 文字堆叠 | **全部重做**（按第 10、11 章） |
| 全部像素美术 | PixelLab 像素风 | **全部替换**为手绘风（第 10 章） |
| `upgrades/meta/*`、meta_shop | 天赋 | 改为萤乡建筑 |
| 圣所/成就文字页 compendium | 文字列表 | 改为书屋图鉴 + 星座 |
| `docs/game_design.md` | 旧设计 | 标记作废 |

## 2. 新增模块

| 模块 | 类型 | 职责 |
|---|---|---|
| `game/bloom/bloom_field.tscn/.gd` | 场景 | 网格数据、开花推进（10 Hz）、`TileMapLayer` 渲染、开花率信号 |
| `game/bloom/trail_recorder.tscn/.gd` | 场景 | 记录光迹点、`Line2D` 显示、自交检测、发出 `loop_closed(polygon)` |
| `game/dawn_clock.gd` | 节点 | 黎明进度、阶段事件、夜魇触发 |
| `components/light_source/` | 组件场景 | 替代 `light_radius` |
| `components/motion/*` | 组件场景 | 第 12 章动效库 |
| `skills/<id>/` | 场景 | 角色被动/主动/大招 |
| `core/data/skill_data.gd`、`lamp_art_data.gd`、`wick_data.gd`、`lens_data.gd`、`building_data.gd` | Resource | 数据驱动 |
| `ui/theme/main_theme.tres` | Theme | 按第 10 章重做：字体、9 宫格面板、按钮四态 |
| `ui/components/*` | 场景 | 图标按钮、货币条、进度条、等级格、卡片、提示气泡 |
| `assets/shaders/*` | 着色器 | 第 12 章 §4 |

## 3. 里程碑

| 里程碑 | 内容 | 完成标准 |
|---|---|---|
| **M5 垂直切片** | 阿萤（3 技能）；萤火草坡；花开 + 圈光 + 黎明 + 暗潮；灯术 4（萤弹/环火/光脉/回旋星）+ 灯芯 6；敌人 团团/墨蝠/扑灯蛾/啃花虫 + 1 精英 + 夜魇·大眼睛；**主菜单 / 出征 / HUD / 升级卡 4 画面按 UI 稿实现**；新美术（主角、4 敌、地面、花、街灯、UI 框体与图标）；动效库核心 8 个 | 外部试玩 5 人：30 秒内发现开花、首局完成圈光 ≥ 4/5 人 |
| M6 内容扩充 | 花铃/星川/铜壶；晶石洞 + 织雾婆；灯术 8、灯芯 10、透镜 3；精英 3；萤乡建筑 + 书屋图鉴 + 星座；夜深 1–10 | 首次通关 2–3 小时，全解锁 10 小时+ |
| M7 打磨 | 新 BGM/SFX、无文字教学、性能真机测试、手柄全覆盖、长夜模式、花海图分享 | 中端安卓 60 FPS；所有界面手柄可操作 |
| M8 上线准备 | SDK 接入、商店物料（暂缓） | — |

### M5 任务拆分（建议顺序）

1. 文档冻结 → 美术：主角/敌人/地面/花/UI 框体候选图（先出 2–3 个方向确认）。
2. `LightSource` 改造 + 删除拾取磁铁 + 光照系数。
3. `BloomField`（开花 + 渲染 + 开花率）。
4. `TrailRecorder` + 圈光 + 反馈。
5. `DawnClock` + 刷怪改为按进度。
6. 阿萤三技能（`skills/`）。
7. 敌人行为（扑灯蛾、啃花虫）+ 夜魇·大眼睛。
8. Theme + UI 组件库 → 4 个核心画面。
9. 动效组件库。
10. 单元测试：开花推进、圈光面积、黎明公式、光照系数、存档迁移。

## 4. 风险

| 风险 | 影响 | 对策 |
|---|---|---|
| 网格开花性能（4096 格 + 花精灵） | 手机掉帧 | 10 Hz 扫描、包围盒裁剪、花精灵上限 600、远处只换图块 |
| 圈光判定在大量敌人中"手感不准" | 挫败 | 24 px 吸附闭合、最近 0.3 秒线段不参与、可视化提示 |
| 手绘美术生产量大 | 进度 | 先做 M5 所需最小集；统一提示词模板 + 校色流程 |
| 新玩法不被理解 | 核心卖点失效 | 无文字教学 + 试玩验证标准（§3） |

## 5. 待决问题（GDD Review 核对清单）

- [x] **1. 画风精度（已定）**：**不简化**，全面采用高清手绘 2D 生图静帧，停用 PixelLab。
- [x] **2. 主角形象（已定）**：选定 **方案 C**（星夜绒边斗篷 + 发光萤火触角 + 小火苗水滴灯，见 `images/hero_candidate_c.jpg`）；方案 A（苔绿新芽）可留作「花铃」设计参考。
- [ ] **3. 标准一局时长**：10 分钟上限（开花多可缩到 ~7 分钟）是否合适？
- [ ] **4. 游戏名**：中文《灯守》、英文 *Lantern Keeper*，是否确定？
- [ ] **5. GDD 评审与 M5 启动许可**：待你审阅完 `docs/gdd/` 全部章节并提出修改意见后，再决定 M5 的范围与开工时机。
