# DemoGame（暂名《守夜灯火 / Lantern Keeper》）— Agent 项目规则

> 本文件对所有在本仓库工作的 AI Agent **始终生效**，优先级高于 `.agents/skills/` 中任何第三方 skill。
> skill 与本文件冲突时，**以本文件为准**（例如：skill 示例里在 `_ready()` 用代码连接静态子节点信号 → 本项目改为 `.tscn` 里的 `[connection]`）。

## 0. 项目速览

| 项 | 约定 |
|---|---|
| 类型 | 2D 黑暗光照题材 类幸存者 Roguelike（单摇杆移动 + 自动攻击 + 升级三选一） |
| 引擎 | Godot **4.7**（本机为 Mono 版，但**只用 GDScript，禁止 C#**） |
| 渲染器 | `gl_compatibility`（PC 与手机统一，覆盖低端安卓） |
| 平台 | Steam（PC 买断）、Android / iOS（海外：免费 + 激励视频 + 去广告内购）、TapTap 国内（无版号：仅测试，不商业化） |
| 基准分辨率 | 1280×720（横屏），stretch `canvas_items` + aspect `expand` |
| Godot 可执行文件 | `GODOT_BIN=/Users/huzz/Software/Godot_mono.app/Contents/MacOS/Godot`（不在 PATH，所有命令须显式设置） |

## 1. 🚨 场景优先（Scene-First）—— 硬性规则

**`.tscn` 是结构的唯一真相来源，代码只负责行为与数据。**

1. **静态结构必须写在 `.tscn` 里**：节点树、节点类型、`@export` 属性赋值、碰撞形状、Sprite/纹理、UI 布局（Container/锚点）、Theme、AnimationPlayer 动画、分组 `groups=[...]`。
   - ❌ 禁止在 `_ready()` / `_init()` 中用 `Node.new()` + `add_child()` 搭建一个场景本应固有的子节点。
   - ❌ 禁止用代码 `add_theme_*_override()`、手动设置 `position/size` 来摆放 UI 布局（用 Theme `.tres` 或在场景中设置）。
   - ❌ 禁止"构建期生成场景"的模式（godogen 的 `extends SceneTree` builder 脚本、GDAS `godot-builder`/`ui_assembler`）。
2. **允许在运行时做的事**：实例化**预制好的** `PackedScene`（敌人、子弹、经验宝石、伤害数字、升级卡片、菜单弹窗），并对其设置数据（`setup(data)`）、位置；对象池复用；把预制好的节点 `show()/hide()`、填充 Label 文本/列表数据。
3. **信号连接**：
   - 同一场景内的**静态**关系 → 写成 `.tscn` 里的 `[connection signal=... from=... to=... method=...]`。
   - **运行时实例化/对象池**的节点、**EventBus（autoload）**订阅 → 代码 `signal.connect(callable)`。
4. **每个可视场景都必须能单独打开、单独运行（F6 测试）**：打开 `.tscn` 时在编辑器里就能看到其代表性构图，而不是空壳等 `_ready()` 填充。
5. **每个可复用部件是独立的 `.tscn`**（Health、Hurtbox、Hitbox、PickupMagnet…），通过实例化组合，而非代码拼装；"复制场景只改 export" 的情况用**场景继承**（`enemy_base.tscn` → `slime.tscn`）。
6. **编写/修改 `.tscn`、`.tres` 的方式（按优先级）**：
   1. 首选 `godot` skill 的 dispatcher 结构化操作：`scene_batch` / `add_node` / `instantiate_scene` / `configure_node` / `configure_control` / `attach_script` / `connect_signal`（无头事务式写入，不会产生畸形树）。
   2. 新建整份场景时可手写文本，**必须**先读 `.agents/skills/godot/references/tscn_format.md`，并遵守：
      - 头部写 `[gd_scene format=3]`，省略 `load_steps`；**永不编造 `uid://`**，新引用省略 `uid=` 只写 `path=`。
      - 所有 `[ext_resource]`、`[sub_resource]` 在首个使用它的节点之前；id 文件内唯一；`unique_id=` 不得复制。
      - 根节点无 `parent`；直接子节点 `parent="."`；更深层 `parent="A/B"`（不含根名）；父节点块在子节点块之前。
      - `[connection]` 放在所有节点之后，`from`/`to` 为相对根的路径（根为 `"."`）。
      - 节点名只用 `[A-Za-z0-9_]`；注释用 `;`；字符串用双引号。
      - `%Name` 访问需 `unique_name_in_owner = true`；导出 Node 需同时写 `node_paths=PackedStringArray(...)`。
      - 不要手改 TileMapLayer 的 cell 数据；`.gd.uid` 文件与脚本一起提交、一起移动。
   3. 移动/重命名资源**禁止 `mv`**，用 `.agents/skills/godot/scripts/project/move_resource.py`。
7. 手写场景后必须跑第 6 节的验证流程，其中 **`inspect_scene` 核对节点 path 嵌套**（扁平树、错误的 connection 路径都会静默通过加载）。

## 2. 目录结构（`res://` = 仓库根目录）

```
res://
├── project.godot / export_presets.cfg
├── addons/                  # 仅第三方：GodotSteam、AdMob 插件、gdUnit4/GUT
├── autoloads/               # 全局单例（尽量少）：event_bus, game_state, save_service, settings, platform_services, audio_manager
├── core/                    # 跨功能共享代码
│   ├── data/                #   Resource 类定义：enemy_data.gd, weapon_data.gd, upgrade_data.gd, wave_data.gd, character_data.gd
│   ├── pool/                #   对象池
│   └── utils/
├── components/<name>/       # 可复用部件场景：health/, hurtbox/, hitbox/, pickup_magnet/, light_radius/, drop_table/
├── entities/
│   ├── player/              # player.tscn + player.gd + 美术 + player_data.tres
│   ├── enemies/<name>/      # enemy_base.tscn（基类）、slime/slime.tscn（继承）+ slime_data.tres
│   ├── projectiles/<name>/
│   └── pickups/<name>/      # ember（火种/经验）、chest、heal …
├── weapons/<name>/          # 武器场景 + weapon_data.tres（含进化配方）
├── upgrades/                # 被动道具/升级 .tres
├── stages/<name>/           # 关卡场景 + wave_table.tres + 音乐
├── game/                    # run.tscn（一局游戏的组合根：World/Camera/Spawner/HUD/Overlay）
├── ui/
│   ├── hud/  level_up/  run_end/  pause/  touch_controls/
│   ├── menus/{main_menu,options,meta_shop,character_select}/
│   └── theme/               # main_theme.tres, fonts/
├── assets/                  # 仅"真正共享"的素材：audio/{sfx,music}, vfx, shaders, fonts
├── localization/            # *.csv（zh_CN / en）
├── tests/                   # gdUnit4 / GUT 测试
├── docs/      (.gdignore)   # 设计文档、模板
└── tools/     (.gdignore)   # 构建/导出/CI 脚本
```

- **素材就近放置**：某个敌人专属的图、音效跟它的 `.tscn` 放同一目录；只有多处共用才放 `assets/`。
- 文件与文件夹一律 **snake_case 小写**（导出包大小写敏感，macOS 上能跑不代表 Android 能跑）。
- 购买的素材包原始文件放 `assets/_source/<pack_name>/`（加 `.gdignore`），挑出来用的再导入到对应功能目录；授权文件一并保留，并登记到 `docs/asset_licenses.md`。

## 3. GDScript 规范（官方风格指南 + 4.7 静态类型陷阱）

**格式**：Tab 缩进；函数之间空 2 行；行宽 ≤ 100；用 `and/or/not`；双引号；浮点写 `1.0`。

**命名**：文件/变量/函数 `snake_case`；`class_name`/节点名 `PascalCase`；常量/枚举成员 `CONSTANT_CASE`；私有成员 `_` 前缀；**信号用过去式**（`health_changed`、`enemy_died`）。

**脚本内顺序**：`@tool`/`@icon` → `class_name` → `extends` → `##` 文档 → signals → enums → constants → static vars → `@export` vars → 普通 vars → `@onready` vars → `_init/_enter_tree/_ready/_process/_physics_process` 等内置虚函数 → 公共方法 → 私有方法 → 内部类。

**静态类型（强制）**：
- 所有变量、参数、返回值都写类型：`var hp: int = 10`、`func heal(amount: int) -> void:`。
- `:=` 仅在右侧类型同一行可见时使用（`var dir := Vector2.ZERO`）。
- **以下右值禁止 `:=`**：`$Node`、`%Node`、`get_node()`、`instantiate()`（只推断为 Node）；字典/无类型数组取值、`JSON.parse_string()`、无返回类型的函数（Variant 推断在 4.7 默认为 **error**，会导致游戏无法启动）。
  - ✅ `@onready var sprite: Sprite2D = $Sprite2D`
  - ✅ `var enemy: Enemy = ENEMY_SCENE.instantiate() as Enemy`
- 用类型化集合 `Array[EnemyData]`、`Dictionary[StringName, int]`；数学用 `absf/clampf/lerpf/maxi/mini`。
- `class_name` 不得与 autoload 同名；autoload 脚本不写 `class_name`。
- 新增 `class_name` 后必须运行 `--import` 刷新全局类缓存，否则其它脚本报 "Identifier not declared"。
- 禁止 Godot 3 语法：`yield`、`instance()`、`export var`、`onready var`、`connect("sig", obj, "m")`、`KinematicBody2D`、`TileMap`（用 `TileMapLayer`）。
- 敲任何不确定的引擎 API 前，用 `python3 .agents/skills/godot/scripts/docs/api_lookup.py Class.method` 查 4.7 的真实签名。

## 4. 架构规则

- **信号向上、调用向下**：子节点通过信号通知父节点；父节点直接调用子节点方法；禁止 `get_parent().get_parent()`。
- **EventBus**（`autoloads/event_bus.gd`）只承载**跨系统的生命周期事件**（< 15 个，如 `run_started`、`run_ended`、`player_leveled_up`、`boss_spawned`）；同场景内用直接信号。
- **数据驱动**：敌人、武器、升级、角色、波次、局外天赋 一律是 `class_name XxxData extends Resource` + `.tres`，**数值不写死在脚本里**。运行时需要修改的实例数据先 `duplicate()`（或 `resource_local_to_scene`）。
- **局内 / 局外状态分离**：`RunState`（每局重置：时间、等级、武器、种子）与 `MetaProfile`（永久：货币、解锁、天赋）严格分开，局内数据绝不写入存档。
- **随机数**：每局使用带种子的局部 `RandomNumberGenerator`（可按用途拆分子种子），禁止全局 `randi()`/`randf()`；关键掉落用 Shuffle Bag / 加权表。
- **UI 是无状态视图**：只监听信号显示数据、只发出意图信号，不直接改游戏数据。升级三选一、暂停、结算等以**叠加层**形式出现（不切场景），暂停时 UI `process_mode = ALWAYS`，Tween 设 `set_ignore_time_scale(true)`。
- **平台差异封装**：Steam、广告、内购全部经由 `autoloads/platform_services.gd`，内部用 `Engine.has_singleton("Steam")` / `OS.has_feature("steam")`、`OS.has_feature("mobile")` 判断并在不可用时降级为空实现。游戏逻辑**不得**直接调用 Steam/AdMob API。
- **输入抽象**：所有操作走 Input Map 动作（`move_left/right/up/down`、`pause`、`confirm`…），键盘/手柄/触屏统一用 `Input.get_vector()`；手机虚拟摇杆是 `ui/touch_controls/` 下的预制场景，按 `OS.has_feature("mobile")` 显示（或调试开关强制显示）。
- **存档**：存"数据"不存对象；JSON + 整数 `version` 字段 + 原子写入（写 `.tmp` → 保留 `.bak` → 重命名）+ 迁移；读取时拒绝更高版本；**禁止用 Resource/`store_var(allow_objects=true)` 存档**（可被注入脚本）。手机端在 `NOTIFICATION_APPLICATION_PAUSED` 时保存，PC 在 `NOTIFICATION_WM_CLOSE_REQUEST` 时保存。设置用 `ConfigFile` 存 `user://settings.cfg`。

## 5. 性能规则（类幸存者 = 大量实体）

- **从第一天起对象池化**：敌人、子弹、经验/火种、伤害数字、命中特效。回收时重置全部状态，并用 `set_deferred` 关闭 `monitoring/monitorable` 或 `process_mode = DISABLED`，不要只是藏到屏幕外。
- 禁止 `free()`，一律 `queue_free()`；`_process` / `_physics_process` 热路径中不分配对象、不 `load()`、不 `get_node()`；场景用类作用域 `const X: PackedScene = preload(...)`。
- 统计敌人数量用计数器/信号，**不要遍历子节点**；屏幕外的实体降频或停用处理。
- 碰撞层/掩码最小化（层规划见 `docs/architecture.md`）；大量实体时优先 Area2D 重叠而非射线。
- 实体数量到达数百且 profile 证明瓶颈时，才升级到 MultiMesh / PhysicsServer2D 方案（属于运行时渲染优化，不违反场景优先）。
- 预算（中端安卓）：60 FPS；draw call < 100（2D 批处理：图集 + 共享材质）；脚本 < 4 ms/帧；粒子 < 2000。**先测量再优化**，在真机 release 包上测。

## 6. 验证流程（完成定义 Definition of Done）

所有命令在仓库根目录运行。Godot 运行在沙箱外（需用户批准），先跑不需要 Godot 的 lint：

```bash
# ① 静态 lint（无需 Godot，<1s）：Godot3 API、:= 推断、死节点路径、缺失 connection 方法、res:// 大小写…
python3 .agents/skills/godot/scripts/debug/lint_project.py . --pretty

# ② 刷新导入与全局类缓存（新增 class_name / 资源后）
GODOT_BIN=/Users/huzz/Software/Godot_mono.app/Contents/MacOS/Godot timeout 120 "$GODOT_BIN" --headless --path . --import

# ③ 全项目校验：加载并实例化每个场景、节点配置警告、物理层检查
GODOT_BIN=... python3 .agents/skills/godot/scripts/debug/validate_project.py . --warnings-as-errors

# ④ 运行主场景/指定场景并收集结构化诊断
GODOT_BIN=... python3 .agents/skills/godot/scripts/debug/run_project.py . [res://path/scene.tscn] --quit-after 300 --timeout 90

# ⑤ 冒烟：逐个启动所有场景 + 输入模糊测试（检测泄漏/卡死）
GODOT_BIN=... python3 .agents/skills/godot/scripts/debug/smoke_scenes.py . --seconds 2 --jobs 4 --fuzz

# ⑥ 单元测试
GODOT_BIN=... python3 .agents/skills/godot/scripts/test/run_tests.py .
```

- 一个任务只有在 **lint 0 error、validate 0 error 0 warning、相关场景运行无 `SCRIPT ERROR`** 后才算完成。退出码 0 不代表无错（运行时 SCRIPT ERROR 只中止该函数），以诊断输出为准。
- macOS 上无头模式遇致命错误会卡在系统弹窗：**所有 Godot 调用都要加 `timeout`**，124 视为失败。
- 手写 `.tscn` 后额外跑 dispatcher `inspect_scene` 核对节点路径与 connections。
- 逻辑类改动（伤害公式、经验曲线、存档迁移、随机表）要有单元测试；无法自动验证的部分要明确告诉用户哪些没验证。

### 6.1 视觉一致性硬门禁（用户追加）

- 游戏实机必须与用户批准的生图设计保持一致，逐项核对颜色、布局、间距、边框、阴影、素材比例及细节；不能以“风格相似”代替验收。
- 当前已批准的组合是原稿 UI + 阿萤 C 和新版 PixelLab 角色素材。原始参考与其哈希必须保留，禁止用后生成的新图替换参考来消除差异。
- 用户已明确接受武器槽保留 5 个等级点，对应真实五级玩法；原稿 3 点不再是这一项的验收要求。其余视觉要求不变，不扩大此例外。
- 游戏为横版。整页界面效果稿须一张图对应一个 16:9 页面或状态；多页面拼板只表达美术语言与图标语义，不得据此实现窄竖向页面。独立横版布局参考需用户确认。
- 使用实际引擎截图校验，记录分辨率、种子、游戏状态与截图来源；概念图、展示场景和受控战斗 fixture 不得冒充自然游玩或发布版证据。
- 使用 `tools/visual_compare.py` 输出差异图、叠加图及分区指标。不得以自动裁切、配准、调色、放宽阈值或大面积遮罩制造通过。
- 随机战斗的设计差距比较与确定状态的同帧回归须区分。批准的新角色及真实数据变化应明确记录，不能隐去；数值指标不是完成百分比。
- 功能、测试、导出通过均不能替代视觉通过。存在差异就保留未通过状态、列出差异并继续修正，不得宣称已经商业终验完成。

## 7. 可用 Skills 索引（`.agents/skills/`，按需加载）

| 场景 | Skill |
|---|---|
| 一切 Godot CLI 操作、编写/修改 tscn/tres、lint、校验、运行、导出、API 查询 | **`godot`**（主力工具链） |
| 场景拆分、组合 vs 继承 | `scene-organization`、`godot-nodes-scenes`、`component-system` |
| GDScript 写法 / 代码评审 | `gdscript-patterns`、`godot-code-review` |
| 数据 `.tres` | `resource-pattern` |
| 武器/技能/Buff/冷却 | `ability-system` |
| 全局事件 | `event-bus` |
| 状态机 | `state-machine` |
| 2D 基础、相机、音频、粒子、Tween | `2d-essentials`、`camera-system`、`audio-system`、`particles-vfx`、`tween-animation` |
| 打击感（震屏、顿帧、闪白） | `game-feel` |
| HUD / 自适应 UI | `hud-system`、`responsive-ui` |
| 输入、触屏、手机生命周期 | `input-handling`、`mobile-development` |
| 性能 | `godot-optimization`、`performance-optimization` |
| 存档 | `save-systems`（以本文件第 4 节为准） |
| Roguelike 设计（局内外分离、种子、元进度） | `roguelike` |
| 测试 / 调试 | `godot-testing`、`godot-debugging` |
| 导出 / 上架 Steam | `export-pipeline`、`steam-publish` |

设计/生产文档模板见 `docs/templates/`（game-brief、GDD、milestone、sprint、release/launch checklist、steam 认证）。

## 8. 版权与第三方

- `.agents/skills/` 中的第三方 skill 来源与许可证见 `.agents/THIRD_PARTY_NOTICES.md`（均为 MIT / Apache-2.0）。
- **禁止**把 LGPL 项目（如 thedivergentai/Game-Dev-Agentic-Skills）的代码复制进 `res://`；仅可参考思路后自行实现。
- **不使用** Maaack's Godot Game Template（维护者明确拒绝 AI Agent 使用其仓库）。
- 所有购买/下载的素材、字体、音效须在 `docs/asset_licenses.md` 登记来源与授权；Steam 商店问卷须如实披露 AI 生成内容。

## 9. 工作方式

- 先读后写：改动前先读相关 `.tscn` 与脚本，遵循已有约定。
- 小步提交：每个可验证的功能点完成并通过第 6 节验证后 `git commit`（Conventional Commits，如 `feat(player): add light radius`）。
- 不确定的设计决定（玩法数值方向、付费点、美术风格）先问用户，不擅自决定。
