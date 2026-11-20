# 调试与避坑问题记录（Issues Log）

> 按时间追加每一次暴露出的核心问题、根因与避坑红线，供后续沉淀为 Skill 约束。

---

## Issue #001（2026-11-19）：特效大量使用裸圆圈与等宽线条，视觉廉价且无技能辨识度
- **现象**：实机体验中，技能爆发/光脉/死亡/暗雾/预警/护盾几乎全表现为单色圆圈或弧线，投射物尾焰只是极细的等宽纯色 `Line2D`。
- **根因**：
  1. `assets/vfx/bloom_burst.gd` 用 48 边形 `Line2D` + 均匀 `draw_circle` 承接了几乎全部爆发特效，未做 Shader 噪声扰动、Additive 发光或按技能分型；
  2. `entities/projectiles/glimmer_shot/glimmer_shot.tscn/.gd` 的 `Trail` 缺少 `width_curve`、`gradient`、Additive 材质、流动 Shader 与伴随粒子；
  3. `game/night/night_world.gd` 的 `_draw()` 直接用 `draw_circle` / `draw_arc` / `draw_line` 画暗雾、电弧、灯阵、护盾与预警。
- **避坑红线**：
  - 禁止直接用裸 `draw_circle` / `draw_arc` / 等宽无渐变 `Line2D` 作为正式战斗特效；
  - 所有战斗 VFX 必须满足“高温内核 + Shader 有机形体 + 粒子余韵”三层结构，并兼容 `gl_compatibility`。

## Issue #002（2026-11-19）：技能音效刺耳杂乱、与 BGM 打架
- **现象**：音乐与技能音效整体难听，战斗中技能一多就显得杂乱且缺乏打击感。
- **根因**：
  1. 2026-11-18 批次将 `create_music` 生成的 6 首器乐曲切片充当 20 个战斗 SFX（如 `wpn_pulse.wav` 长达 `0.87s` 的水晶和弦），导致带固定音高与长尾音的音乐碎片在高速触发 + 随机 `pitch_jitter` 下严重跑调并互撞；
  2. 未使用 PixelLab 专用的 `create_sound_effect` 工具，也未按“短瞬态 + 物理/元素噪声体 + 极短尾音”的肉鸽战斗音效标准制作；
  3. `default_bus_layout.tres` 无 Limiter、无 Music 中频挖槽 EQ、无武器高频柔和过滤；`AudioManager` 无同类并发上限与声像微扩散；
  4. 战斗 BGM 编制中高频过于琐碎、缺低频律动骨架，且开头存在 ~288ms 静音。
- **避坑红线**：
  - 禁止从音乐曲目切片作为高频战斗 SFX；
  - 战斗发射/命中 SFX 必须是干声、短促（发射 0.08~0.22s，命中 0.06~0.12s）、以瞬态和元素/物理质感为主；
  - 旋律性反馈（升级/选卡/觉醒）必须统一调性、禁用大幅随机跑调抖动；
  - 音频总线必须配置 Master 限幅器 + Music 中频避让 + 武器/受击/UI 分轨。

## Issue #003（2026-11-19）：Additive 重叠冲击波过曝洗白画面 + PixelLab `create_sound_effect` 服务端超时
- **现象**：
  1. 首版 `vfx_shockwave.gdshader` 在多盏灯笼脉动或觉醒双波叠加时，因为 `blend_add` 乘以 `1.25` 叠加亮芯闪光，导致中心爆白、掩盖敌我可读性；
  2. PixelLab MCP `create_sound_effect` 连续 8 个任务 10 分钟未启动并报错退款（服务端故障），而 `create_music` / `make_music_loop` 正常可用。
- **根因与改法**：
  1. 冲击波 Shader 整体增益降至 `0.76` 以下、减小 `core_color` 漂白权重、中心留透明暗底、`CoreFlash` 透明度压至 `≤ 0.42`，并为 `prism` 单独新增 `effect_mode = 6` 纯星芒折射火花（零圆环）；
  2. 编写 `tools/audio/craft_roguelike_sfx.py`（扫频 Biquad 滤波噪声 + 指数下坠低频打击体 + Karplus-Strong 物理拨弦 + 5.2~7.6kHz 柔和高频滚降）生成 17 个干声/同调 SFX，与 PixelLab 新生成的 D 小调无缝循环战曲配合。
- **避坑红线**：
  - 凡是会被多实例重叠触发的 `blend_add` 范围特效，单层 alpha 上限不得超过 `0.75~0.85`，并保留透明暗心确保怪物轮廓始终清晰；
  - 任何需要覆盖 `NightWorld._draw_warning_circle` 的测试夹具（如 `tests/fixtures/boss_warning_capture.gd`）依赖 `_draw_boss_warning` / `_draw_warning_circle` 作为预警数据入口，重构渲染层时应保留方法签名并将预警坐标路由到 Shader 层。

## Issue #004（2026-11-19）：HUD 右下角弧形三格槽半满静态贴图（未接逻辑）
- **现象**：主界面右下角 `Space` 主动技按钮外侧的弧形 3 格槽永远只亮左半边（约 1.5 格），玩家误以为有未触发机制或显示 Bug。
- **根因**：`assets/shaders/reference_hud.gdshader` 仅对 `Space` 内圆（`r < 76`）和 `Q` 内圆（`r < 44`）做了冷却/充能扇形遮罩；外侧弧形 3 格是原稿底图烤死的静态像素，未绑定任何游戏数值。
- **改法方向**：要么将该弧形槽真正接入实时状态（如大招充能/被动层数/主动充能），要么清理底图确保 HUD 上每一个进度槽都 100% 映射真实数值。

## Issue #005（2026-11-19）：终局 Boss 机制单薄、十几秒融化且无击杀退场动画导致结算极其突兀
- **现象**：最终 Boss 没什么特殊招式，后期构筑十几秒就打完，击杀瞬间立刻切到结算页，毫无仪式感。
- **根因**：
  1. `night_content.tres` 中 Boss 基础血量仅 3000~3400，面对满级觉醒构筑 DPS 瞬间蒸发；
  2. `_resolve_boss_cast` 只有 6 秒一次的 5 发黑红球 + 招小怪循环，缺乏阶段转场、招牌机制与压迫感；
  3. `_kill_enemy` 击杀 Boss 当帧直接把 `dawn` 拉到 `0.96+`，数帧内直接触发 `dawn_reached` 强切结算，完全没有慢动作终结技、Boss 崩解爆光退场动画与黎明转场缓冲（约 2.2~2.8s）。

## Issue #006（2026-11-19）：结算页残留已废弃花海功能、选中框错位、暂停页纯文本堆砌
- **现象**：花海机制已关闭（`field.flowers_enabled = false`），结算页却仍显示「本夜花海」「100% 花开」「保存花海图」及多余的「本局奖励已保存」；灯术/灯芯槽 Hover/Focus 边框错位且详情重复显示；暂停页「歇一会儿」左对齐文字杂乱且按钮竖排三行。
- **根因**：`equipment_slot.tscn` 中 `Highlight` 被放进带 `border_width` / `content_margin` 的 `PanelContainer` 内部导致内缩双框，同时原生 `tooltip_text` 弹出黑框与底部详情重复；UI 未随 v0.6+ 玩法迭代同步重构。
- **解决**：将 `Highlight` 移出 `PanelContainer` 成为同级覆盖层精准贴合外框，默认关闭 `show_native_tooltip`；重构 16:9 结算页（4 KPI 卡 + 本夜战报 + 1+4 构筑 + 有界可滚区）与暂停页（18 属性有界可滚 + 当前构筑 + 一行三按钮）。
- **避坑红线**（已同步写入 `AGENTS.md` §6.2）：不显示玩家看上下文就能明白的多余状态文案；所有面板须居中标题 + 图标/卡片结构化排版；动态增长区一律放进明显边界的 `ScrollContainer` 内，禁止缩小字号。

## Issue #007（2026-11-19）：实机截图验收捕获的 3 个跨分辨率 / 叠层 UI 坑
- **现象**：1280×800（16:10 expand）下顶部提示条压住了位于 `ReferenceLayout` 内的计时器；打开暂停/结算（`keep_world = true`）时 `HUD` 内带 `z_index` 的 `DebugDock` 和 `RunTimer` 穿透压在弹窗上方；`DebugDock` 收起后外框未自动收缩高度。
- **根因**：`ReferenceLayout` 锚定屏幕垂直居中，在非 16:9 下与顶部锚定节点坐标系不同；`HUD` 子节点使用较高 `z_index` 会在 `keep_world = true` 时越过同级 `Pause`/`Result` 绘制。
- **避坑红线**：
  1. 屏幕顶部居中的计时器与事件提示条必须在同一顶锚定坐标系下垂直排布；
  2. `HUD` 内任何仅战斗期可见的叠层控件（`DebugDock`、`RunTimer`），在 `NightShell.show_page` 切到非 `hud` 页时必须显式隐藏；
  3. 折叠面板隐藏子容器后调用 `reset_size()` 回收多余空白高度。



