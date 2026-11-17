# 设置页独立实现与来源记录

2026-11-17。责任范围：`ui/menus/reference_options/`、共用
`ui/common/window_close/`。主控制器及其它页面由总控接入。

## 参考与用户修订

- 原批准稿：`docs/production/reference/settings_landscape_proposal.png`，SHA-256
  `b88dba32aba9a8792b783efe286b919122de991becc1db2e4cd27ce33d84d7ac`。
- 最新关闭修订：`docs/production/reference/settings_close_only_revision.png`，SHA-256
  `85f8e077c74bb41773366960ea69dff618f4782e3ae9859aa18716f64205d668`。
- 交互依据：`docs/production/ui_navigation_rules.md`。删除底部重复返回，右上 X
  发出 `settings_back`，不代表退出游戏、取消已即时应用的设置或放弃本局。
- 原图均保留，未改写原始字节。原稿布局被定向修订，不将旧返回按钮当成当前验收要求。
- 两张图为 1672×941；1280×720 与 1920×1080 对照显式使用统一缩放/留边，
  不宣称原生同尺寸逐像素回归。严格阈值保持工具默认，无排除区域。

## 组件及接口

`reference_options.tscn` 是可独立 F6 的 Control；结构、布局、主题和静态信号均在资源中。
四个既有 slider row 和三个既有 toggle row 作为 PackedScene 复用。

- `fill(data: Dictionary)`：静默填入 master/music/effects/shake 0..1 与
  flash/fullscreen/guidance 布尔值；`apply_settings` 为同义入口。
- `command_requested(action: String, value: String)`：滑杆是归一化字符串，
  开关是 `"1"` / `"0"`，`key_bindings` / `settings_back` 是空字符串。
- `focus_default()`：聚焦总音量。静态闭环焦点顺序为四滑杆、三开关、键位入口、X。
- `get_action_control(action: String) -> Button`：返回 key_bindings 或 settings_back
  对应按钮，未知命令返回null；宿主恢复焦点无需依赖本页内部路径。
- F6 初始值读取真实 Settings；嵌入时由主控制器 fill。视图不写模型、存档或窗口模式。
- 取消输入只在本场景独立运行且可见时处理；嵌入时留给主控制器处理层级、返回来源、
  暂停保持和焦点恢复，避免与键位捕获取消冲突。
- `ui/common/window_close/window_close.tscn` 根节点是 Button，48×48 最小命中，
  金色圆形 X、悬停/按下/禁用/焦点状态、tooltip 和可访问名称。推荐面板右/上内距16；
  设置页按目标构图使用右24/上12。静态 pressed 信号由宿主连接，不内置退出行为。

## 素材使用

- `art/settings_parts.png` 是原批准稿的逐字节生产副本，最终仅取无字的面板内纹理；
  `art/settings_parts_revision.png` 是修订稿的逐字节副本，取外框和四周场景。
- `art/settings_components.png` 是built-in imagegen生成并定向清理透明背景的生产图集，
  只含功能图标、叶饰和空木按钮。提示词/源路径/哈希见同目录
  `settings_components_source.json`。它没有替换或重新定义批准稿，不含游戏物品图标。
- 背景仅渲染面板之外的四个区域；面板边框用 draw_center=false 的九宫格。没有整页
  概念图铺底的渲染节点，没有透明交互控件覆盖静态滑杆/文字/开关。
- 正式文字、百分比、滑杆进度、开关状态、焦点、按钮均由真实 Control 产生。
- 使用项目现有字体 `ui/theme/night_font.tres`；不把生成字形作为字体，不重绘游戏物品。
- 共用 X 是项目原创 SVG，沿用现有设置图标体系，不含第三方代码或图片。
- 本文是本任务的独立来源记录；未改并行工作线正在维护的 `docs/asset_licenses.md`。

## 当前验证与未通过项

结果在 `build/reports/reference_options_page/`。捕获来自实际 Godot 4.7.2
Compatibility/ANGLE 渲染器，独立设置视图，不是自然战斗或主控制器集成证据。
`model_defaults.png` 来自隔离用户目录内真实 Settings 默认值；
`proposal_values_fixture.png` 是显式 80/65/75/30 与开/关/开构图 fixture。
每次捕获输出 manifest，记录分辨率、数据、实际发送命令和九个焦点路径，seed=null。

首次材质对照保存于 `before_materials/1280x720/compare/`：全图 MAE 16.34699，
SSIM 0.69333，覆盖率1.0，严格门禁未通过。该结果不是完成百分比。
差异包括图标不透明底色、木按钮材质、拨钮形状与文字、标题装饰、细线/圆角/阴影。
保留失败结果并继续调整，不以控件测试通过代替视觉通过。

修订后的实机与比较在 `final/1280x720/`、`final/1920x1080/`：

| 视口 | 全图MAE | SSIM | 默认严格门禁 |
| --- | --- | --- | --- |
| 1280×720 | 14.04611 | 0.72168 | 未通过 |
| 1920×1080 | 13.91406 | 0.75151 | 未通过 |

两份报告全图覆盖率1.0、excluded_fraction=0、thresholds_changed_from_default=false。
比较包含frame_header/sliders/toggles/keybindings分区及overlay/difference/heatmap。
原始文件不自动裁切、配准、调色或遮罩；只是显式letterbox参考到实际视口。
字体为项目真实字体，图标与材质为生产部件，因此仍有字形、发光、比例及边框细节差距；
该页面仍不能宣称严格视觉验收通过。

第二轮已清除标题碎字、图标和叶饰的矩形背景，拨钮文字改为内部的真实Label，
状态同时影响文字与把手位置。键位图标/文字整体居中；左行收紧为74像素以对齐参考。

最终结构inspect为80节点、9条页面静态连接，路径存在性全部核对；两分辨率body布局
ui_report均66可见控件、0 findings。单测7/7；三个本目录场景fuzz 3/3；
直接启动主设置场景120帧无SCRIPT ERROR；全项目335文件validate为0错误0警告。
全项目另有3条既有物理层hint（world_mover相关），并非warning，本任务未改其碰撞约定。
设置目录另有5条空Button.text的静态hint：文字实际由其子Label显示并有accessibility名称；
不是空白交互。开关初始Label可见性也写在场景中，编辑器未运行时不会叠出开/关两字。
键鼠、Tab九项闭环、手柄方向导航、键位/X意图、standalone取消一次以及模型未被视图
修改均由真实push_input事件验证。双分辨率捕获显式使用Dummy音频，不代表音频设备验收。

已跑通过7项行/整页单测，设置目录validate 0错误0警告；共用X同样0错误0警告。
首次渲染使用系统音频/OpenGL自动探测曾有驱动诊断，保留原日志；后续明确使用
`--rendering-driver opengl3_angle --audio-driver Dummy` 并在捕获结束等待
AudioManager.shutdown，最新1280捕获日志无错误和警告。

主控制器持久化、从菜单/暂停返回和键位页取消捕获由总控集成验证，
本独立视图的测试不证明这些全流程已经通过。
