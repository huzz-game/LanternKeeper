# 设置页独立实现与来源记录

2026-11-17。责任范围：`ui/menus/reference_options/`、共用
`ui/common/window_close/`。主控制器及其它页面由总控接入。

采样上下文更正：本文早期 `before_materials/`、`final/`、`material_revision/`
独立截图，以及后续 `font_trial_f61ebff/`、`readonly_boundaries_f61ebff/`
分析均使用项目默认 **nearest**。当时设置根未显式过滤，捕获脚本也未覆盖过滤；
真实应用中的 NightShell 根为 **linear+mipmap**。上述证据保留，但不能当成
真实宿主采样证据。最新独立/嵌入一致性验证见文末。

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

## 两项材质修订（基于 67afa3a）

本轮仅调整键位按钮木纹/叶饰及七个卡片的底色、细纹和内阴影。
74像素行高、全部控件位置、字体、真实数值、输入及宿主接口保持上一版。
木按钮使用新生成的独立透明部件 `art/settings_wood_button.png`，SHA-256
`aead325b898bd1af9ad14a13a82d5808a9d71e4d3cf1aa9139a4efcff7e76488`。
完整提示词、生成源路径和生产 Atlas 区域见 `settings_wood_button_source.json`；
不修改批准参考。卡片表面由静态 ShaderMaterial 绑定，仅影响底板，不作用于子控件。

实机证据另存 `build/reports/reference_options_page/material_revision/`，保留此前
`final/` 失败证据。每尺寸含真实默认值、键盘焦点、明确参考数值 fixture 截图及
manifest；来源是提交前工作区，`captured_worktree=true`，记录完整文件哈希并验证
捕获前后相同。渲染为 Godot 4.7.2 Compatibility/ANGLE + Dummy 音频，seed=null。

| 视口 | 前版全图MAE → 本轮 | 前版SSIM → 本轮 | 默认严格门禁 |
| --- | --- | --- | --- |
| 1280×720 | 14.04611 → 13.01062 | 0.72168 → 0.72963 | 未通过 |
| 1920×1080 | 13.91406 → 12.87459 | 0.75151 → 0.75898 | 未通过 |

使用同一原始参考、同一分区配置及默认阈值，覆盖率1、无遮罩、无配准/调色。
1280键位分区MAE由45.04703降至29.55658，SSIM由0.10016升至0.33342；
滑杆分区MAE由26.96698降至24.43118，开关分区由28.59269降至27.06507。
框头分区完全不变。指标下降不表示完成比例或终验通过。

只读形状测量（不是比较遮罩）：木按钮暖色外接框从 `[723,476,356,44]` 变为
`[724,469,362,54]`，参考约 `[723,468,363,55]`。左卡片空白样本RGB中位数
从18/9/27变为22/12/47（参考22/13/48），右卡片变为25/11/42（参考25/10/41）。
双尺寸捕获的所有控件矩形均与上一版manifest一致。

本轮目录lint/validate均0错误0警告；inspect仍80节点、9条静态连接且路径有效；
既有7项单测全部通过；3个场景fuzz全部通过、0错误/警告/findings；两个尺寸均通过
8项实际输入检查且渲染日志干净。没有重新声称本轮全项目校验或主控制器集成验收。
剩余差异包括字体、滑轨/开关细柔发光、图标面积及黄色强度、框边厚度。
总控已要求本轮提交后保持生产稳定，下一轮先做字体独立快照A/B，再排其它材质修订。

## 独立场景纹理过滤一致性修复

设置根显式增加 `texture_filter = 4`（CanvasItem.LINEAR_WITH_MIPMAPS），
匹配 NightShell 既有值。只增加这一行场景属性，字体、字号、控件尺寸、数值及
材质风格均不变；不改变真实宿主原有采样方式。

有效证据：`build/reports/reference_options_page/filter_context_verified/`。
独立运行与真实主场景打开设置后，均填入同一80/65/75/30及开/关/开fixture，
释放焦点后捕获1280×720；Godot 4.7.2 Compatibility/ANGLE、Dummy音频，seed=null。
两份manifest记录根过滤4、viewport默认0、实际CanvasItem祖先过滤链、全部
可见控件矩形、捕获命令及截图哈希；源码捕获前后哈希一致。

`parity/report.json`：两种运行上下文 **pixel_identical**，MAE=0、SSIM=1、
coverage=1，默认阈值通过，无配准、留边、调色或遮罩。
两份控件矩形完全一致，也与修复前冻结fixture一致；仅采样方式明确化。
这是1280固定状态的上下文一致性证据，不扩展为双尺寸或自然游玩验证。

与批准原稿的比较另存 `reference_comparison/`，仍使用既有显式letterbox与
原分区、默认阈值：MAE=12.95447917，SSIM=0.73190815，coverage=1，**未通过**。
上下文一致不能替代批准原稿视觉验收。

本轮目录lint/validate 0错误0警告，7/7单测，3/3场景fuzz且0 findings，
inspect为80节点、9条静态连接，两个实际渲染日志无错误或警告。
首个 `filter_context/` 使用dispatcher重序列化，产生414行格式/结构表达差异，
因此未选为最终最小改动候选。事后核对发现其独立/嵌入PNG分别与最终版本逐字节一致；
大diff不证明继承覆盖丢失，撤回此前对此的过早归因。最终恢复原场景字节后仅应用
过滤属性，重新捕获以上有效证据。
旧图像与指标没有被替换或重新计算，字体与边界旧报告的采样限制已明确标记。

工具取证在 `filter_context/forensics/`：保留before原件、原始after捕获时SHA、
操作payload、日志、四个实际工具脚本的事后快照/SHA/mtime。操作完成时间为
2026-11-17 23:38:56 +08:00，晚于QA修复266e169（23:27:07）与43c524a（23:34:38）；
四个脚本事后读取内容与43c524a一致（换行归一化比较），且mtime早于该操作。
这些哈希是事后采集，不冒充执行时记录。
原始after场景字节当时未备份；仅保留了捕获时SHA。另有明确标记的隔离重建after，
其SHA与原始after不一致，不能冒充原件。目前没有证据证明这两次QA修复后仍有
本任务所述继承覆盖丢失问题；本轮不修改工具。

## 滑轨与开关材质单变量A/B（2026-11-18）

从6b0f5b7建立独立快照，始终使用显式filter=4与Sans550，按固定顺序每次只增加
一个试验变量。没有更换字体、参考图、fixture数值、控件布局锚点或点击区域。
证据在 `build/reports/reference_options_page/material_ab/`；每组保存实际引擎
默认值/焦点/参考数值三张截图、源码快照与哈希、输入检查、日志、全画布及局部比较。

| 1280单变量步骤 | 全图MAE | SSIM |
| --- | --- | --- |
| 00 filter4基线 | 12.95448 | 0.73191 |
| 01 仅外槽18px | 13.13337 | 0.72683 |
| 02 再收窄内芯12px | 13.17694 | 0.72546 |
| 03 滑轨绘制中心上移2px | 12.54549 | 0.74354 |
| 04 旋钮可见实体约26px | 12.54330 | 0.74362 |
| 05 滑轨柔光3→5px | 12.53053 | 0.74425 |
| 06 开关实体高度36px | 12.51999 | 0.74415 |
| 07 开状态柔光 | 12.51971 | 0.74417 |
| 08 深棕色开字、去其阴影 | 12.51414 | 0.74386 |
| 09 开关绘制整体上移4px | 12.25326 | 0.74903 |

前两组放大了旧垂直偏差，保留失败结果，没有把单独尺寸变化直接当成改善。
各指标并非单调改善：第06、08组SSIM略降；第04、05组总音量局部MAE略升。
第09组结合绘制位置修正后，四个滑轨及三个开关局部MAE/SSIM全部优于00基线。
局部ROI是固定矩形补充诊断，未用作全图遮罩；原阈值、coverage=1不变，全部组
全画布严格门禁仍为FAIL。`ab_summary.json`保留逐项结果与原有节点矩形差异；
`reference_baseline_candidate_details.png`是参考/基线/09的原像素局部摘录，
不冒充整页引擎截图。

1920使用同一filter4另拍11_baseline_1920与10_final_1920：
MAE **12.71771→12.04341**，SSIM **0.76118→0.77463**，原稿门禁仍FAIL。
不要与早期nearest字体试验或旧材质截图混作同上下文比较。

保留的生产实现是09：Theme设置外槽绘制高度18、内芯12、滑轨绘制上移2；
保留28px旋钮纹理画布与真实数值映射，仅缩小其SVG可见实体至约26px。
开关SVG实体约94×36；新增项目原创 `icons/toggle_glow.svg`，由静态OnGlow
TextureRect显示，代码只同步开关可见状态。既有SVG和Theme均为原生矢量/资源调整，
没有编辑批准图或新生成概念图，没有把合成页面充当实机。

开关图形通过check_v_offset=-4上移；OnText/OffText及OnGlow跟随同一绘制偏移。
原锚点、控件尺寸、所有输入控件矩形不变；三个可见状态Label的矩形y明确上移4px，
不能宣称所有节点矩形不变。字号与Sans550、百分比数据、主控制器接口保持原值。
引擎Slider的绘制偏移机制参考其[官方实现](https://github.com/godotengine/godot/blob/master/scene/gui/slider.cpp)，
实际行为以本机4.7.2捕获和矩形记录验证，没有复制引擎源码。

写回生产后全项目lint/validate 0错误0警告，既有7/7单测、3/3场景fuzz，
无运行错误/警告/findings；inspect为82个场景状态节点、9条静态连接。
每个独立捕获均通过既有8项真实输入检查。新增OnGlow来自预制场景，不运行时拼装。
`production_context/`在真实主场景打开设置及独立运行下捕获同一1280fixture：
两者pixel_identical（MAE0、SSIM1、coverage1），且与候选09 PNG逐字节一致。
1920证据来自独立快照，未声称本轮另做了生产1920宿主捕获。

剩余差异包括滑轨渐变/细边与旋钮水平位置、开关细部高光和发光形状、文字字重与
其它既有框边/图标差异。此提交是已验证改善，不是整页原稿精确复现或商业终验完成。

## 滑块原生横向映射（2026-11-18）

本轮只调整四个内部HSlider的原生宽度/居中布局、轨道绘制边界与端点命中范围。
外层卡片、锚点、字体Sans550、filter4、批准参考及严格比较阈值不变。
最终HSlider矩形x=326.5、宽326；启用center_grabber后由引擎统一处理0到100%的
绘制、点击与拖动，不对80%等特定值单独修正。新增settings_track.gd只将横向
命中范围向两侧各扩展半个旋钮纹理宽度，保证端点圆钮外侧可点击/拖动。
父场景静态挂载该脚本，未运行时创建节点或重新实现数值映射。

已查本机4.7.2 API与[对应版本Slider源码](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/gui/slider.cpp)：
HSlider的grabber_offset是纵向偏移；center_grabber=0时原生跨度扣除旋钮纹理宽度，
为1时使用控件全宽且旋钮中心到达两端。绘制和鼠标映射采用同一设置。
render-only offset_transform移动外观却不相应移动输入坐标，因此淘汰该候选。

证据在 `build/reports/reference_options_page/mapping_ab/`，均为固定fixture实机，
不是自然游玩。`geometry_and_input_audit.json`与`horizontal_mapping_details.png`
记录原像素测量。原图1672×941的轨道阈值边界均x423..861，四旋钮中心分别
769/701/745/554。按既有显式letterbox生成1280基准后，观测轨道x323..658；
最终候选x323..659，阈值边界约有1px不确定性。以下是1280像素中心读数：

| 真实值 | 参考 | a5基线 | 最终 |
| --- | --- | --- | --- |
| 80% | 587 | 582.5 | 586.5 |
| 65% | 536 | 536.5 | 537.5 |
| 75% | 569.5 | 567.5 | 570.5 |
| 30% | 423.5 | 427.5 | 423.5 |

参考图四点并非完全线性，原生线性范围不会同时逐像素吻合全部点。
原图中心与重采样图中心受抗锯齿/阈值影响，不能把两者简单缩放后混用。
阈值分割仅用于边界诊断，不是比较门禁遮罩；全画布coverage仍为1。

| 候选 | MAE | SSIM | 端点输入结果 |
| --- | --- | --- | --- |
| 00 基线 | 12.25326 | 0.74903 | 36/36 |
| 01 仅center_grabber | 12.27283 | 0.74876 | 16/36，淘汰 |
| 03b render-only偏移+扩展命中 | 12.18620 | 0.75015 | 真实可见点20/36，淘汰 |
| 04 原生布局+扩展命中 | 12.19221 | 0.75017 | 36/36，保留 |
| 06 右侧轨道再缩1px | 12.19340 | 0.75012 | 36/36，视觉略退，淘汰 |

03曾在逻辑坐标测试中得到36/36；改用实际绘制坐标复核后，50%点击得到52%，
因此该旧结果不能证明输入正确。最终检查保留可见坐标审计与逐条断言。
候选初稿还误改Focus左扩展3→4，最终恢复3并重新捕获生产版；默认fixture指标
不受影响，焦点截图以production_1280/1920为准。

1280最终相比基线的四滑轨MAE分别为26.6539→24.7745、17.7948→17.8354、
20.3501→19.3591、16.9156→14.9423；音乐局部略退，未隐去。
1920生产截图MAE=11.98244、SSIM=0.77559，对应上一轮同filter4基线
MAE=12.04341、SSIM=0.77463。全部参考比较仍为FAIL，指标不是完成百分比。

隔离A/B项目继承早期材质试验骨架，再覆盖当时生产设置/Theme文件。
旧runner的manifest.base_commit=6b0f5b7仅是遗留骨架标识，不能代表完整试验源码；
实际覆盖来源以 `build/settings_mapping_ab/source_manifest.json` 的base_head与逐文件
SHA为准，各候选另存source_manifest和源码快照。最终production_1280/1920来自
真实工作树，manifest已明确该来源并验证设置源码捕获前后相同。

生产1280/1920均通过36项滑块检查与既有8项输入检查，覆盖0/50/100%、两端外侧
点击与跨端拖动、手柄端点限幅。保存0/50/100%实机图，端点旋钮未被卡片裁切。
7/7单测、3/3场景fuzz（0错误/警告/findings）；inspect为82节点、9连接，
四Slider嵌套与预制场景静态连接正确。

首次全项目lint/validate及production_context宿主运行被并行结算页的
%RetryCaption缺失阻塞。虽然该次独立/嵌入PNG像素相同，宿主日志含SCRIPT ERROR，
故该目录不能作为无错宿主验收证据，保留原始日志。

结算页同步后重新运行，全项目lint与validate均0错误0警告。新的
`production_context_verified/`独立与真实宿主日志均干净，捕获前后源码哈希一致；
两张1280图pixel_identical（MAE0、SSIM1、coverage1），且与production_1280的
proposal_values_fixture.png逐字节一致。1920为真实生产源码独立运行，未声称
另做1920宿主捕获。本轮只通过横向映射修正的功能与回归验证，整体视觉仍未通过。
