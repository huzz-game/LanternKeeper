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
- **UI 参考生图比例与真实图标保真约束**：生成任何 UI 参考效果图时，必须在提示词中显式锁定真实视口占比与项目实机图标风格（例如：战斗 HUD 底部技能栏总高度严格控制在屏幕高度的 **10% 左右**、不压缩主战场视口；必须参考并保持角色立绘、真实技能/被动图标与场景比例一致），禁止生成夸张放大或脱离实机图标语义的装饰画，以免丧失 1:1 参考价值。
- 使用实际引擎截图校验，记录分辨率、种子、游戏状态与截图来源；概念图、展示场景和受控战斗 fixture 不得冒充自然游玩或发布版证据。
- 使用 `tools/visual_compare.py` 输出差异图、叠加图及分区指标。不得以自动裁切、配准、调色、放宽阈值或大面积遮罩制造通过。
- 随机战斗的设计差距比较与确定状态的同帧回归须区分。批准的新角色及真实数据变化应明确记录，不能隐去；数值指标不是完成百分比。
- 功能、测试、导出通过均不能替代视觉通过。存在差异就保留未通过状态、列出差异并继续修正，不得宣称已经商业终验完成。

### 6.2 UI 信息克制与无冗余文本规范（用户追加）

- **禁止堆砌多余状态文本**：玩家通过页面上下文或直觉就能自然理解的状态，不要额外写说明文字（例如：进入结算页默认已保存奖励，不显示“本局奖励已保存”；战斗中无需弹出“升级了”之类的冗余提示；玩家靠画面能直接感知的范围类属性如光域，不在主 HUD 上硬塞数字，留到属性面板需要时再展示）。
- **图标与短文本合理搭配，禁止纯文本堆砌**：弹窗与面板（如暂停页、结算页）必须采用“居中标题 + 图标/卡片结构化排布”，避免左对齐白字列表糊成一团；底部主要操作按钮优先采用整洁的一行横向排布。
- **动态扩展区用有界滚动容器，禁止硬缩内容**：属性列表、被动/特质槽位、输出构成等会随版本或构筑增长的区域，必须置于**具有明显视觉边界（凹陷深色底槽 + 细金内框）的 `ScrollContainer`** 内，条目保持固定清晰尺寸与字号，仅在内容超出容器时自动显示定制滚动条与边缘可滚提示。
- **战斗顶部提示分级分流**：战斗期间的顶部提示只承载有行动价值的事件（怪物/精英/首领预警、中立环境事件），通过差异化配色与样式让玩家一眼区分，不混入琐碎系统流水账。

### 6.3 设定驱动玩法与表现（核心硬规则 · 用户追加）

- **一切玩法与表现必须紧扣背景、名称、形状与特性**：设计怪物行为、施法、死亡/消亡动画、受击反馈、技能交互或关卡机制时，**必须从实体的世界观背景、名称语义、外形材质与核心特性出发进行差异化设计**，严禁所有怪物或技能千篇一律套用同一套模板或同一个通用消亡动画。
- **优先 PixelLab 逐帧动画，严禁程序 UV 切片/裸几何拼凑**：
  - 怪物与角色的**释放技能动画、死亡/消亡动画**优先使用 PixelLab MCP（`animate_image_pixminimax` / `animate_image` / `animate_character`）基于实机首帧生成原画风一致的真逐帧精灵表，**禁止用程序算法对静态图做 UV 切块抛物线甩飞来冒充死亡/肢解动画**。
  - 命中火花、爆炸、冲击波等战斗特效同样严禁使用 `draw_line` / `draw_arc` / 裸几何多边形，或**在空白底片上仅靠纯数学公式（如 `exp(-r^2)` 同心平滑素圆环）敷衍**；必须使用高精细手绘贴图/逐帧精灵动画配合专用 Shader 与柔光粒子材质制作，确保与整体暗夜绘本手绘插画美术语言完全融合。
- **按实体层级做动画轻重分级**：
  - **普通小怪**（如《团团》《墨蝠》《蚀影虫》）：同屏数量多，死亡动画须短促利落（4~8 帧、不搞满屏碎块），贴合材质快速融化/散烟/干瘪褪散；特例机制怪（如《扑灯蛾》）保留短促蓄燃预警与磷粉殉爆连环伤。
  - **中大型 / 精英怪**（如《大雾团》《熄灯精》《罩灯骑士》《剪影匠》）：须补齐专属**施法动作**，死亡采用**两段式演出（濒死前置失衡/抽搐/蓄变 → 正式消亡）**。
  - **终极 Boss**（如《夜魇·大眼睛》《夜魇·织雾婆》）：须具备专属**施法动画**与**三段式高潮终结演出（前置濒死挣扎裂光 → 核心崩解爆发清场 → 余韵光尘收束）**。

### 6.4 通用战斗组件、双碰撞体与 UI 同源对齐规范（用户追加）

- **双向双碰撞体严格分离（玩家与所有怪物：脚底移动碰撞 ≠ 躯干受击碰撞）**：
  - 2.5D 俯视角角色与**所有怪物**的地形移动碰撞体（`WorldMover`）位于脚底锚点（`position`），用于顺滑绕开岩石与树干；
  - 战斗受击碰撞体必须覆盖实体的真实可视身躯——玩家走 `LanternHero.get_hurtbox_center_world()` + `hurtbox_radius` 躯干胶囊，**怪物走 `ShadowEnemy.get_hurtbox_center_world()` + `is_hit_by_circle()` 全身躯干胶囊**；
  - **严禁**在任何弹道命中、范围伤害（`area_damage`）、环绕武器（`_tick_orbit_blades`）或追踪制导中直接拿脚底 `hero.position` / `enemy.position` 做受击判定，防止子弹视觉穿肩/穿胸却漏判。
- **严禁静默吞伤害 / 零反馈格挡**：
  - 任何格挡（如罩灯骑士外圈护盾）、护盾吸收、闪避或无敌状态拦截命中时，**禁止静默 `return`**；必须给予明确可感知的视听反馈（如格挡银白闪光 + 格挡火花 + 「格挡」飘字 + 轻脆金属音；护盾全额吸收给冷银蓝边缘脉冲；闪避给残影波纹），让玩家一眼区分“未命中”与“命中但被格挡/吸收”。
- **实体与武器关键帧锚点规范（`WeaponAnchor` / `CastAnchor` / `BodyCenter`）**：
  - 发射型与回收型技能（普攻、萤弹、光棱、灯桩、星絮、回旋星发射与回收）统一从角色通用 **`WeaponAnchor`（按动画帧同步、随左右翻转镜像，如阿萤的灯笼中心）** 发射与回收；Boss/精英施法光效与弹幕同样锚定到**具体器官/武器像素坐标**（如大眼睛正瞳孔中心、织雾婆星月法杖尖端）；
  - 环绕/护身型技能（环火/日轮、光脉、护盾）统一以 **`BodyCenter`** 为中心。
- **弹道三类命中与穿透规范（禁止“视觉穿模无反应”）**：
  - ① **非穿透弹道（`pierce_left == 0`）**：命中首个目标**立即销毁**并触发火花与伤害反馈；
  - ② **有限穿透弹道（`pierce_left > 0`）**：每穿透 1 名目标递减次数，次数耗尽立刻销毁；
  - ③ **永久穿透/环绕/回旋型技能（如环火/日轮、回旋星）**：**必须每帧做连续真实碰撞检测**并配合单目标独立受击冷却（ICD），绝不允许只靠技能冷却周期做一次性假判定。
- **玩家与怪物受击反馈差异化**：
  - 怪物受击为纯白闪白 + 倾倒击退 + 受击火花 + 伤害飘字 + 血条显现；
  - 玩家受击必须具备清晰独立的自我警示反馈：**屏幕四周红晕脉冲（`HurtVignette`，护盾全额吸收时改显冷银蓝脉冲）+ 角色暖红闪痛与微幅受击僵直/无敌闪烁**。
- **血条与能量槽的同源零偏移规范**：
  - 玩家头顶血条禁止塞入突兀黑线刻度；护盾与血量共用同一根血条柱，护盾以**灰白色紧接在当前血量右侧**展示；
  - 禁止在 AI 生成的扁平 UI 整图上硬猜圆心/角度坐标去叠画进度条或能量槽；所有 HUD 能量槽必须通过独立可复用组件（如 `CharacterEnergyGauge`）采用**同源参数化 SDF 或精确蒙版裁剪**实现 0 像素偏移，并支持按角色数据驱动切换不同槽型与配色；
  - 严禁使用裸 `Polygon2D` 光柱或 `draw_arc` 充当场景道具光效、防御指示或特效。
- **后置击打效果回归门禁（强制）**：
  - 凡新增或修改怪物、角色、武器、弹道或受击/格挡逻辑，必须运行通用合同单测 `tests/test_combat_hit_contract.gd`（全图鉴遍历验证全身受击胶囊、全武器击打反馈、非静默格挡、三类弹道穿透与双碰撞体受击），全绿方可视为完成。

### 6.5 画风定调、阵营视觉语义与特效合批规范（核心硬规则 · 用户追加）

- **项目真实画风铁律（非像素 / 非 HD-2D）**：
  - 本项目为 **「高精细 2D 手绘暗夜绘本 / 奇幻插画风」**（高分辨率柔边深色描边 + 细腻厚涂/水彩笔触 + `TEXTURE_FILTER_LINEAR` / `LINEAR_WITH_MIPMAPS`），**不是像素风，也不是 HD-2D 像素风**。
  - 静态精致资产（弹头、地面预警法阵、毒雾池、UI 图标、场景物件、立绘）**严禁使用低分辨率锯齿像素画 + `TEXTURE_FILTER_NEAREST` 混贴到高清手绘场景中**；必须保持高分辨率手绘插画质感与平滑描边（`LINEAR` / `LINEAR_WITH_MIPMAPS`）。
- **视觉即记忆（先于文字建立本能条件反射）**：所有技能、弹道、地面预警、毒雾与光效必须形成**全游戏绝不破例的阵营视觉铁律**，让玩家在毫秒级反应中凭直觉一眼分清敌我，不靠读说明书理解。
- **阵营色域隔离与明暗反转铁律（紧扣《守夜灯火》世界观）**：
  - **我方（灯火 / 光明阵营）＝「亮芯发光 · 暖光系」**：内芯永远是明亮暖白 / 金琥珀，光辉收拢在暖金、琥珀与清透月白区间；不同玩家技能靠**外形轮廓与运动轨迹**区分（萤火、飞星、灯桩、飘絮、星束），**严禁做成廉价七彩霓虹，严禁侵入敌方黑核/猩红危险色域**。
  - **敌方（夜魇 / 暗影 / 危险阵营）＝「黑芯吞光 · 猩红/深蚀暗危系」**：**严禁把敌方弹幕做成发金发白的彩色光球**；敌方弹道、地面危险预警与毒区必须采用明暗反转的**漆黑/深暗内核 + 刺目猩红或暗绯红危险描边**，一眼传达“吞光、致命、必须躲避”的压迫感。
  - **敌弹内部层级区分必须在同一危险色域内完成**：可切碎虚影轻弹 = 较细、暗蚀紫黑带碎烟感（直观可打散）；不可切碎重弹 / Boss 弹幕 / 致命预警 = **实心纯黑吞光核 + 极刺目猩红/血红尖刺描边**（直观不可碰、必须走位躲避）。
  - **场景与中立环境**：保持低饱和夜蓝紫 / 冷石基调，把高对比度留给前景敌我双方。
- **弹道与特效分工、禁“换皮素几何”及合批性能硬约束（防简陋 + 防掉帧）**：
  - **严禁「纯数学 Shader 换皮素几何」**：不仅禁止 `draw_circle` / `draw_arc` / `Polygon2D`，同样**严禁在纯白空底片上仅用纯数学公式（如 `exp(-r^2)` / `smoothstep` 同心圆环）画规则平滑的素红圈/素光圈**来冒充地面预警、毒区、法阵或范围特效。
  - **形靠高精细手绘贴图（防简陋）**：弹头主体、地面预警法阵、暗影瘴气池、冲击波纹路等具象轮廓必须先有**高精细手绘有机造型贴图**（带真实笔触、棘刺、符文裂纹或非对称墨迹，杜绝规则几何与低像素锯齿）。
  - **动靠 Shader（防僵硬）**：在手绘贴图之上，由专用 Shader 负责旋转、充能扩张进度、流体蠕动、边缘危光与脉动呼吸。
  - **快靠共享材质与合批（防掉帧）**：高频池化弹体（如 `GlimmerShot`）**严禁对高频 `ShaderMaterial` 使用 `resource_local_to_scene = true`**，必须按弹种/阵营预制共享 `.tres` 材质实现 2D 自动合批；**严禁在每颗小弹体下挂独立 `CPUParticles2D`**，碎屑/火花由全局共享粒子池统一发射。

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
