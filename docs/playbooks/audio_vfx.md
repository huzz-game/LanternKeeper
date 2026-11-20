# 音频与特效制作手册（Audio & VFX Playbook）

> 面向 `gl_compatibility` 渲染器的 2D 暗夜类幸存者 Roguelike。目标：算法/Shader 特效做出**层次感、光焰质感与技能辨识度**；音频做出**爽快反馈、高频不吵、与 BGM 和谐共存**。

---

## 一、现状体检（2026-11-19）

### 1. 特效核心问题：全靠“裸圆圈 + 等宽线条”
- **[bloom_burst.gd](../../assets/vfx/bloom_burst.gd)**：几乎所有爆发/光脉/灯桩/击杀消散都复用同一个 `Line2D`（48 边形单色圆圈缩放）+ 10~16 个均匀 `draw_circle` 小点；无 Additive 发光混合、无中心闪光（core flash）、无噪声扭曲或火焰边缘、无粒子拖尾。
- **[glimmer_shot.gd](../../entities/projectiles/glimmer_shot/glimmer_shot.gd)**：所有投射物尾焰是固定 14 点、等宽（2.2~5.5px）、无 `width_curve`、无颜色渐变、无 Additive 混合、无火焰/能量流动 Shader、无火星粒子的裸 `Line2D`。敌方弹幕（`shadow_bolt` / `abyss_orb`）仅是纯色 `Polygon2D`。
- **[night_world.gd](../../game/night/night_world.gd) `_draw()`**：
  - 暗雾/毒池（`hazards`）= 半透明紫圆 + 紫框；
  - 灯桩/地脉（`beacons` / `leylines`）= 直线 + 单圈；
  - 护盾（`total_shield` / `_radiant_shield`）= 单根 `draw_arc`；
  - 斩击（`_slash_arcs`）= 单根 `draw_arc`；
  - 星隙（`_star_rifts`）= 蓝圆 + 蓝框；
  - 环绕火种（`orbit`）= 单色底圆 + 贴图，无拖尾光弧与火舌；
  - 光棱链（`prism`）= 2 点直线，无折线电弧与节点火花；
  - 敌方预警（`_draw_warning_circle`）= 4 层嵌套裸圆圈。

### 2. 音频核心问题：把“音乐切片”当技能音效 + 零混音总线
- **致命根因**（见 [manifest.json](../../assets/_source/pixellab/audio_2026_11_18/manifest.json)）：当前全部 20 个 SFX **并非用音效工具生成**，而是用 `create_music` 生成了 6 首器乐曲（水晶钟琴/竖琴/木鼓/圆号），再从曲子里硬切出 `0.15s ~ 1.27s` 的音乐片段当作技能音效！
  - `wpn_pulse.wav` 长达 `0.87s`、`wpn_dandelion.wav` `0.64s`、`wpn_prism.wav` `0.60s`、`wpn_star.wav` `0.50s`，全都带着**固定音高、和弦与长混响尾音**；
  - 战斗中每秒多次触发，叠加 `pitch_jitter = 0.06~0.10`（随机偏离 ±1~1.7 个半音），把带旋律的器乐切片拉到彻底跑调，又和另一调性的 BGM 互撞，必然听起来杂乱刺耳；
  - `hit.wav` 是木琴音乐里的单音，缺少真实肉鸽受击的“低频闷响 + 短促脆裂”。
- **混音总线缺失**（见 [default_bus_layout.tres](../../default_bus_layout.tres)）：
  - Master 无 `HardLimiter`（叠音易爆）；
  - Music 无中频挖槽 EQ（1kHz–3.5kHz 与战斗 SFX 抢同一频段）；
  - 未拆分子总线（`SFX_Weapon` / `SFX_Impact` / `SFX_UI`），无法针对高频武器做柔和低通（削减 5kHz 以上刺耳高频）与优先级避让；
  - [audio_manager.gd](../../autoloads/audio_manager.gd) 12 路纯轮询，没有同类并发上限、没有左右声道轻微扩散（pan spread）。
- **BGM 问题**：
  - 当前草坡战曲（`bgm_meadow.wav`）编制为“弦乐拨奏 + 马林巴 + 长笛小提琴”，中高频颗粒过于密集，缺乏类幸存者战斗所需的**稳定低频律动（脉冲感）**与**为技能留出的中频空间**；开头还有 `~288ms` 静音。

---

## 二、标杆肉鸽游戏（Hades / Vampire Survivors / Brotato / Noita / Cult of the Lamb）声音设计规律

### 1. 技能音效 3 层结构（绝对不用音乐旋律切片！）
- **Attack（瞬态起音，0~35ms）**：决定爽快感与响应速度。如风声切开、火星噼啪、弦扣弹射、金属轻脆声。
- **Body（主体质感，30~150ms）**：传达元素与重量。
  - **发射/施法**：滤波噪声 Whoosh + 快速俯冲/上扬音高包络 + 微弱元素纹理（火苗呼啸、萤翅轻振、电流滋啦），**干声、短尾（0.08~0.22s）**，避免带明显固定唱名音高。
  - **命中/受击**：80~160Hz 快速下坠的低频 Thump（打击肉感）+ 20~50ms 脆响（碎裂/灼烧），总长 `0.06~0.12s`。
- **Tail（余韵）**：
  - 高频自动武器（萤弹、环绕、星刃）：**几乎零尾音**，防止 1 秒 10 发糊成一团；
  - 低频大招/成圈/觉醒（灯桩成圈、光脉爆发、日耀大招）：才允许 `0.4~1.0s` 的空间展开与低频轰鸣。

### 2. 防听觉疲劳 5 条铁律（类幸存者核心）
1. **高频滚降**：常驻高频自动技能在 `4.5~6kHz` 以上做柔和低通，不刺耳；
2. **分总线优先级**：`PlayerHurt / BossAlert / Awaken` > `Impact / Burst` > `AutoWeapon` > `BGM`；
3. **中频给 SFX 让位**：Music 总线在 `1.5~3.5kHz` 轻挖 `-2 ~ -3.5 dB`（EQ pocket），BGM 不抢战斗清晰度；
4. **音高策略区分“无调性”与“有调性”**：
   - 噪声/物理类 SFX（发射、受击、爆裂）：允许 ±5%~8% 随机音高打破机械重复；
   - 旋律/奖励类 SFX（升级、选卡、觉醒、点亮路灯）：**锁定在 BGM 同一调性的五声音阶**，绝不随机乱跑调；
5. **武器成长听感**：同一技能觉醒/高阶时，不是单纯加大音量，而是**略微压低基频 + 叠加一层低频重击/空灵泛音**，听得出“变强了”。

### 3. 肉鸽 BGM 制作规律
- **明确律动骨架**：稳定的低音脉冲/轻打击乐推进节奏（115~135 BPM 常规战斗，140~155 BPM 首领战），让走位与自动射击有“踩点感”；
- **中频留白**：主旋律音色集中且克制，不要同时堆满长笛+小提琴+马林巴+钟琴把中高频塞满；
- **清晰分层**：营地/菜单温暖松弛 → 战斗紧凑带神秘暗夜感 → Boss 压迫推进；无缝循环且首尾无静音空隙。

---

## 三、算法/Shader 特效制作规律（面向 `gl_compatibility`）

> 原则：算法生成完全没问题，但**禁止裸几何图元（单色圆、等宽线）**，每个特效至少满足 **“3 层视觉叠加 + 动态生命周期曲线 + 专属辨识轮廓”**。

### 1. 通用 3 层公式（所有技能特效基准）
1. **高温内核（Core）**：极短促、高亮偏白/暖白的核心闪光（Additive 混合，前 15% 生命周期达到峰值后迅速回落）；
2. **程序化形体（Shader Body）**：使用自定义 `.gdshader`（极坐标噪声 / FBM 火焰扰动 / 径向扭曲冲击波 / 锯齿折线电弧 / 旋转符文纹路），赋予有机边缘与流动感；
3. **逸散粒子（Particles）**：`CPUParticles2D`（`gl_compatibility` 稳定兼容）配合 `scale_amount_curve`（先略膨后缩至 0）与 `color_ramp`（白热 → 金橙 → 深红透明）及柔光贴图，留出“余烬/花瓣/星尘”残影。

### 2. 投射物尾焰标准（替代裸 `Line2D`）
- **双层尾焰**：
  - 外层宽焰（`width_curve` 头粗尾尖、Additive 混合、带滚动噪声/火焰褪色 Shader、暖橙到暗红透明渐变）；
  - 内层亮芯（更细、白金到明黄渐变，保持高速运动时的锐利指向感）；
- **弹头光晕**：Additive 径向辉光 Sprite（随飞行微幅呼吸闪烁）；
- **伴随粒子**：极少量世界坐标（`local_coords = false`）火星/萤尘粒子，飞行时向后飘散。

### 3. 各类特效去“圆圈化”方案
| 旧表现（裸圆圈） | 新方案（程序化 Shader + 粒子） |
|---|---|
| `BloomBurst`（单色圆环 + 均匀点） | 升级为多模式特效场景：冲击波 Shader（内暗外亮、噪声撕裂波峰、主波+二次余波）+ 中心星芒闪光 + 方向性火花粒子 |
| `hazards`（紫圆） | 地面涡旋暗雾 Shader（FBM 翻涌浓雾 + 边缘侵蚀微光 + 缓慢上升紫黑孢子点） |
| `prism`（2 点直线） | 多段抖动折线电弧（双层：粗外发光 + 细白热电芯）+ 命中点电火花爆裂 |
| `orbit`（底圆 + 图标） | 弯月拖尾弧光（Shader 火焰残影）+ 旋转灼热核心 + 环绕余烬 |
| `beacons` & `leylines`（直线 + 单圈） | 流动能量光丝 Shader（脉冲光点沿连线穿梭）+ 地面灯阵符文微光 |
| 护盾（单圆弧） | 六边/蜂巢或波纹折射护盾 Shader（边缘菲涅尔发光 + 呼吸脉冲） |
| 敌方预警（4 个同心圆） | 径向充能光纹 Shader（边缘符文刻度 + 渐亮收缩高能核 + 触发瞬间闪白） |

---

## 四、后续实战调优记录

### 2026-11-19 第一轮：阿萤全套战斗 VFX 去圆圈化 + 尾焰重做 + 肉鸽混音总线与音效/战曲重制

#### 1. VFX 改造清单（6 个自定义 `.gdshader` + 4 个场景升级，全部 `gl_compatibility` 兼容）
- **新增 Shader 与共享纹理**：
  - `assets/shaders/vfx_trail_flame.gdshader`：流动 FBM 火舌/能量尾焰（`UV.x` 沿尾到头渐消、`blend_add`）
  - `assets/shaders/vfx_shockwave.gdshader`：7 模式程序化爆发（0=暖金光脉波、1=蒲公英花瓣绽放、2=暗影烟雾消散、3=灯桩菱形符文+星芒、4=日耀日冕爆燃、5=弯月斩击、6=光棱零圆环星芒折射）
  - `assets/shaders/vfx_energy_orb.gdshader`：敌方双级弹幕与星枪 Shader（可击碎幽紫灵焰 `shadow_bolt` vs 不可击碎黑红金边日蚀球 `abyss_orb`）
  - `assets/shaders/vfx_dark_hazard.gdshader`：FBM 翻涌暗紫瘴气池 + 漂浮孢子点
  - `assets/shaders/vfx_telegraph.gdshader`：带旋转符文刻度、向外充能波与临爆脉冲的敌方/首领预警（支持圆形与扇形劈砍）
  - `assets/shaders/vfx_shield_aura.gdshader`：挂载在阿萤身上的菲涅尔玻璃灯罩护盾光膜
  - `assets/shaders/vfx_quad_tex.tres` & `vfx_soft_glow.tres`：64×64 纯色 UV 载体与径向柔光粒子贴图
- **场景与脚本升级（严格 Scene-First，运行时零 `Node.new()`）**：
  - `entities/projectiles/glimmer_shot/glimmer_shot.tscn/.gd`：双层头粗尾尖尾焰（`OuterTrail` 火焰 Shader + `CoreTrail` 白热内芯）+ `GlowHalo` 呼吸光晕 + 世界坐标 `EmberParticles` 拖尾火星 + `OrbShader` 替代裸 `Polygon2D`。
  - `assets/vfx/bloom_burst.tscn/.gd`：移除 48 边形 `Line2D` 圆圈与 `draw_circle` 均匀点；`prism` 升级为 9 段抖动折线电弧 + 模式 6 星芒火花；多边形圈光升级为火焰金边 + 中心日耀绽放。
  - `assets/vfx/hit_spark.tscn/.gd`：增加 100ms 瞬态中心柔光闪光 + Additive 柔光火星曲线。
  - `game/night/world_vfx_layer.tscn/.gd`：预置 10 个瘴气池槽、16 个预警槽、4 个星隙槽，彻底取代 `night_world.gd` `_draw()` 里的裸圆圈。
  - `entities/player/ah_ying/lantern_hero.tscn/.gd`：内置 `ShieldAura` 护盾光膜 + `SunEmbers` 太阳余烬粒子。
  - `game/night/night_world.gd`：环火改为弯月火焰彗星拖尾；灯桩/地脉改为 3 层柔光能量丝带 + 穿梭光珠 + 菱形符文；飞蛾冲刺改为双尖脉冲光矛。
- **实机截图自检踩坑（重要规律）**：
  - **Additive 过曝红线**：多发 `blend_add` 冲击波重叠时（如 4 盏灯笼同时脉动或觉醒光脉双波叠加），Shader 增益若超过 `1.0` 会迅速饱和成纯白光团、吞掉怪物可读性。必须把径向波纹 Shader 输出控制在 `0.62~0.76`、内部留透明暗底、中心 `CoreFlash` 透明上限压到 `≤ 0.42`，且 `r > 0.84` 开始做 `edge_guard` 柔和淡出避免出现方形边界。

#### 2. 音频改造清单（混音总线 + 17 个重制 SFX + 2 首 D 小调新战曲）
- **Godot 混音总线**（`default_bus_layout.tres` + `autoloads/audio_manager.gd`）：
  - `Master` 加 `AudioEffectHardLimiter`（`-0.6 dB` 限幅防爆音）；
  - `Music` 加 `AudioEffectEQ6`（在 `1kHz -2.5dB`、`3.2kHz -3.0dB` 为战斗技能挖出清晰口袋，低频 `+1.0~1.5dB` 增强律动）；
  - `SFX` 加温和 `Compressor`，下拆 `SFX_Weapon`（加 `6200Hz` 温和低通防长局耳疲劳）、`SFX_Impact`、`SFX_Priority`（触发时瞬时轻度压低 BGM）、`SFX_UI` 四条子总线；
  - `AudioManager` 增加同类最大并发上限（`SFX_MAX_CONCURRENT = 2`）、BGM 平滑淡入淡出切曲，并区分「物理/元素音（允许微扰动）」与「有调性奖励音（锁 `pitch_scale = 1.0` 绝不跑调）」。
- **17 个 SFX 重制**（`tools/audio/craft_roguelike_sfx.py`，因 PixelLab `create_sound_effect` 当日服务端超时宕机，采用物理建模 + 扫频双二阶滤波噪声 + Karplus-Strong 拨弦）：
  - 高频发射/命中全部干声极短（`wpn_firefly` 0.145s、`hit` 0.095s 低频闷响+火星脆裂、`wpn_star` 0.21s 旋风切空、`wpn_prism` 0.20s 晶棱折电、`wpn_beacon_stake` 0.22s 扎地+点火）；
  - 核心高光与奖励音（`wpn_beacon_loop`、`awaken`、`level_up`、`card_select`、`pickup`）全部锁定 **D 小调五声音阶（D/F/G/A/C）** 与新战曲和谐共鸣。
- **2 首 D 小调无缝循环新战曲**（PixelLab `create_music` + `make_music_loop`）：
  - `bgm_meadow.wav`（126 BPM D 小调：温暖脉冲合成大提琴低音 + 轻柔手鼓/刷鼓推进 + 中频留白 + 稀疏木笛与钢片琴点缀，裁剪 16ms 前导静音，无缝循环 `41.64s → 127.43s`）；
  - `bgm_boss.wav`（144 BPM D 小调：紧凑战鼓与低音大提琴切分 + 暗夜圆号与小提琴，无缝循环 `44.57s → 129.35s`）。

