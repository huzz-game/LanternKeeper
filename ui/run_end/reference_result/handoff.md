# 结算横版视图交接

日期：2026-11-17。状态：功能及接入实现，视觉严格比较仍未通过，不能作为商业视觉终验完成。

## 接口

入口 `res://ui/run_end/reference_result/reference_result.tscn`，根 `Control`，
`process_mode = ALWAYS`。可独立打开与 F6，缺省展示空记录，绝不拿概念花海当本局结果。

- `fill(data: Dictionary)`：ready 前后均可调用，复制输入；模型原字段 `elapsed`，不是
  `elapsedseconds`。其它字段为 `victory/bloom_ratio/kills/reward/saved/can_revive/save_error/
  can_discard_unsaved/progress/cave/arts/wicks`，沿用 `result_data.gd`。
- `action_requested(action: String)`：`photo/retry/return/revive/discard_unsaved`。
  保存、结算、复活、奖励计算和场景导航都由控制器处理。
- `get_action_control(action: String) -> Button`：返回对应实际按钮；未知 action 返回 null。
- `focus_default()`：复活状态聚焦复活，其余聚焦再来一夜。
- `snapshot() -> Image`：导出与所见同一 SubViewport；缺少有效完整快照返回 null。
  调用方应在 fill 后至少经过一次渲染，再读图片。
- `set_photo_status(message: String, detail: String = "")`：独立花海导出反馈，不改变进度保存
  状态。界面显示短句，`detail` 放完整路径等 tooltip；为空时回退到 message。
- `get_result_data() -> Dictionary`：深复制当前数据。
- `detail_requested(data: Dictionary)`：八槽共用组件的真实物品/配方信息；本页也有滚动详情区。

结算没有 X。可见时消费 `ui_cancel`，不结算、不退出、不丢弃奖励；隐藏页不消费取消键。
保存失败和待复活严格分开。`discard_unsaved` 只有模型允许且未保存、不可复活时可用。
各状态主体与底部预留高度一致；保存错误、导出错误均使用固定尺寸可滚动文本区。
两行动按钮右对齐；三行动状态居中。导出反馈不替代奖励保存反馈。

## 真实数据、地图与图标

- `progress` 必须为 4096 个有限、范围 0–1 的 `PackedFloat32Array`。缺失、长度错误、非有限值
  都禁止导出并显示无记录。零花、满花、洞穴状态仍使用真实快照。
- 宽幅地图 `result_flower_map.tscn` 完整显示 2048×2048 数据区域，保持相同比例；两侧是同一
  引擎地形材质的未种植背景，不延伸花开状态。导出也包含这段背景。
- 专用地图使用局部 240 世界单位暖光，不沿用旧缩略图 1500 的全图暖光。
- `result_bloom_field.gd` 是只读总览绘制，按真实格子散列采样，避免 `% 7` 采样形成斜条纹；
  花朵标记稍放大以便总览辨认。未修改世界脚本、世界 shader 或真实进度。
- 八槽必须复用 `ui/common/equipment_slot/equipment_slot.tscn`。本页只有视觉 StyleBox 与
  1.25 倍图标显示覆盖，灯芯框使用全槽高度；物品纹理仍是 `NightIcons.texture_for(id)`
  返回的原对象。`firefly` 与 `bottle` 不替换，灯术五点，灯芯数字徽章，觉醒只加徽章。

## 素材来源

`art/result_parts.png` 是 built-in image_gen 从批准的三种横版稿拆出的生产部件图集：
空白金边面板、无字标题饰条、空白金/木/红按钮与四个功能图标。实际文字、数字、按钮命中、
焦点、地图和装备都是独立 Godot 控件，没有完整效果图铺底。

原始参考路径、SHA-256、生成来源路径、提示词与 RGBA 检查见 `art/manifest.json`。
PNG 的透明区 RGB 仍有棕色，但 alpha 为 0；不得丢掉 alpha。此处为 AI 生成内容，未引入
第三方购买/下载素材；请总控将本清单合并进共享授权登记，当前工作线未修改该共享文件。
背景继续复用既有 `ui/menus/reference_prepare/art/background.png`，字体沿用 Noto Sans SC。

## 验证与证据

执行器 `verify.py` 为每次引擎运行隔离 APPDATA/TEMP/TMP/XDG_DATA_HOME，显式指定 Godot
4.7.2，外层 timeout 120 秒，各子检查也有超时。渲染使用 Compatibility + ANGLE 和 Dummy
音频设备，收尾 await 已有 `AudioManager.shutdown()`。

证据在 `build/result_landscape/`：

- `tests.log`：8 专项、112 断言；状态、完整/错误快照、满/空八槽、五级/觉醒/灯芯、数据不变异、
  鼠标悬停、方向键、手柄 D-pad、Esc/B 不隐式结算、长错误主体不位移。
- `validate.log`：全项目加载实例化，0 error / 0 warning；`run.log`：独立场景运行0诊断。
- `smoke.log`：本工作线两个场景各 2 秒输入与鼠标模糊测试，2/2，0 error/warning/finding。
- `layout_1280.json` / `layout_1920.json`：75 可见控件，0 overlap/offscreen/zero_size。
  1920 为实际输出分辨率，逻辑 UI 仍按 1280×720 的 canvas_items 伸缩。
- `capture_manifest.json`：实际引擎 framebuffer、分辨率、seed、状态与坐标。
  无前缀图片来自 seed42 的短时真实静止运行，其胜利/复活/保存标志仍是受控注入，非自然通关。
- `controlled_full_*`：总控明确授权的对齐夹具。3400 格由实际 `BloomField.illuminate()`
  点亮，显示83%；统计 08:32/412/86 和 4+4 装备为示例输入，**不是自然游玩证据**。
- 两组均拍 1280×720、1920×1080、1672×941；后者与原图同尺寸比较，无缩放、配准、调色
  或遮罩。`capture_source_hashes.json` 记录捕获前后相关源码 SHA，判定是否被并行写入影响。
- `prior_*` 保留重拍前证据；`compare_*` 保留各轮原阈值差异图、叠加图、热图、分区指标。

最终采信冻结证据，而非并行写入期间的 live 重拍：`verify_frozen.py freeze` 复用
`release_gate.make_snapshot`，1134 文件完整前后哈希一致。随后在相同冻结源中只改地图光圈
2400 / 240。`frozen_radius_2400/` 与 `frozen_radius_240/` 各18张截图，两轮捕获均0引擎错误、
0警告、源码stable；`lighting_ab.json` 确认两组唯一源码差异为这两个半径赋值。
小暖光使夜色恢复为蓝灰底，选用240；未改变进度、地形纹理或差异工具颜色。

`compare_frozen_240_*` 对三张1672×941原稿，覆盖率100%、无排除、默认阈值未改：

| 状态 | MAE（0–255） | SSIM | 门禁 |
|---|---:|---:|---|
| 胜利 | 39.0308 | 0.36599 | 未通过 |
| 保存失败 | 38.6462 | 0.35581 | 未通过 |
| 待复活 | 38.5278 | 0.35684 | 未通过 |

数值不是完成百分比。冻结源另跑7专项/86断言和全项目validate均通过。

## 仍未通过的视觉项

原图的蓝紫植被、花型密度和有机花路，与当前真实引擎地图的地形/进度形状仍有区别；不能用
伪造的参考花海替换。标题仍使用 Noto Sans，字体字形、叶枝、主框角和局部发光未逐项一致。
外部背景已改用批准设置页树林，但其具体植被构图不等同于结算原稿。
参考中普通状态 footer 的状态文字位置，与本页统一保存失败预留高度的排布也有差异。
严格图像门禁保持 **未通过**。这些差异不以功能测试、构建或导出成功抵消。

## 工具链注意

历史问题：旧 dispatcher `scene_batch` 保存共享场景实例时曾重复写入子场景信号，并覆盖
ViewportTexture 的本地化实例。`a25d767` 已通过 `GEN_EDIT_STATE_MAIN` /
`GEN_EDIT_STATE_INSTANCE` 保留实例来源，修复此问题。后续优先使用 dispatcher；保存后仍须
核对本页13条静态连接、实例内部信号和本地 ViewportTexture，并跑实际运行验证。

本轮 `a25d767` 之后的保存仍复现另一缺口：8个 Visual/Icon 的已有与新覆盖未持久化，
FlowerMap 的 ViewportTexture 又被写为宿主覆盖。本页已恢复这些覆盖、删除宿主纹理覆盖，
并用 inspect/专项/运行核实；没有改共享槽或工具链。完整复现留在
`build/result_landscape/dispatcher_revision_{original,before_repair,restored}.tscn` 与
`revision_ops.json`，已交总控/QA，后续修复状态以其工具提交为准。

## 透明素材与标题背景修订

2026-11-17 后续修订使用 built-in imagegen 提取四统计符号及单个透明空框，源码图片逐字节
复制，未做后期抠色。来源路径、原参考哈希、完整提示词见 `art/transparency_revision.json`。
四图标保持54×54控件；空框用整张透明 TextureRect，连续圆角底为 `slot_inset.tres`，消除
旧九宫格不透明边条/透明中央造成的拼缝。八个真实装备纹理仍由 NightIcons 提供。

标题48px Noto Sans，通过原58px占位上的独立子Label上移14px显示，未扩大VBox行高。
页外复用设置页 `settings_parts_revision.png` 的四条树林Atlas与深蓝底，不引用完整设置页
作为运行时图片。PhotoStatus新增可选detail参数，不改变24px反馈区域与操作位置。

冻结1149文件后的同源 A/B 位于 `build/result_landscape/transparency_revision/`：
`before/` 为 a256ccc 两个结算控制/场景文件，`after/` 为本轮生产版本，其余源码一致。
每组18张引擎截图；两组最终捕获均0错误/0警告、前后源码哈希稳定。18组坐标记录只有Title
从(360,50,560,58)变为(360,36,560,72)，其余10个记录控件全部相同，Body/footer未推移。
首轮与未完成导入重叠的捕获已被错误门禁拒绝，单独保留 `invalid_import_overlap/INVALID.txt`，
不参与比较。最终用导入完成后的捕获。

`comparison_summary.json` 与 `compare_{before,after}_{state}/` 保留同原图/原阈值比较，
覆盖率100%，无排除、配准、调色或阈值变更：

| 状态 | MAE 修订前→后 | SSIM 修订前→后 | 门禁 |
|---|---:|---:|---|
| 胜利 | 39.0308 → 37.7114 | 0.36599 → 0.38010 | 未通过 |
| 保存失败 | 38.6462 → 37.4892 | 0.35581 → 0.36811 | 未通过 |
| 待复活 | 38.5278 → 37.3914 | 0.35684 → 0.36838 | 未通过 |

本轮修复了统计方底、空槽矩形拼缝、标题比例、星空背景四项；上述指标不是完成百分比。
字体和地图等剩余差异继续保持严格视觉 FAIL，不宣称商业终验完成。

## 装备边界与角标后续修订

本页八个 Icon 的旧1.25倍率改为1.0；保留 NightIcons 的原 Texture2D 对象，没有裁切或
重新生成装备图。灯术连续内底内容边距4px、灯芯独立 `wick_inset.tres` 为6px。
WickRank 的 `z_index=1` 使其棕色不透明底盖住后绘制的Border；静态offset(3,-3)抵消灯芯
内容边距从3变6的位移，保持角标原位置。星图角落可以被角标合理覆盖，不能以缩小整图来
规避角标层级问题。

`build/result_landscape/icon_fit/` 保留16px灯芯内边距的过小候选，`scale_only/` 是1.0倍率
但仍用原3px内边距的对照。两者均非最终定稿。`alpha_fit_report.json` 记录原1.25、1.0、
16px候选及4/6px最终方案的可见尺寸：全alpha>0包络距槽控件外沿最小从-7.91px变为4px；
alpha>16主可见内容的最终四灯芯宽高约为瓶69×86、风铃49×91、星图89×69、玻璃77×79。
alpha>16只用于描述主内容/微弱光晕的尺寸差别，绝不用于改变严格截图比较的阈值或遮罩。
这里的4px是相对槽控件外沿，不声称所有低透明光晕距金色框线内沿也有4px。

总控另报告 `266e169` 已修复嵌套属性覆盖持久化（16项工具回归）；ViewportTexture宿主覆盖
仍由QA独立处理。本轮不对生产页做无关批处理重存。

最终4/6px和角标z=1的实际引擎证据为 `build/result_landscape/icon_fit/final/`，仅满装备
胜利页1280×720、1920×1080、1672×941三张受控状态截图，均已目视检查，不能冒充自然通关。
捕获沿用上轮冻结世界源码，只更新本页三个资源文件，并将冻结捕获脚本限制为这三个输出；
前后源码哈希稳定、运行0错误0警告。最终lint和全项目validate均0错误0警告，7专项/90断言
通过，inspect保留13条本页静态连接。主体布局和按钮位置不变。

最终胜利页原阈值比较保存在 `final/compare_victory/`：MAE37.6006、SSIM0.38223，覆盖率100%，
严格门禁仍FAIL。该轮未重新声称另外两种状态视觉通过；此前三态FAIL证据继续保留。

## 捕获输出路径契约

`capture.gd` 默认写入 `user://result_landscape/`，不依赖源码中存在build目录。
`LANTERN_RESULT_CAPTURE_DIR` 可覆盖为绝对路径；相对路径会明确失败，开始前创建输出目录。
`verify.py` 显式传入自身源码根下 `build/result_landscape` 的绝对路径；两个冻结封装通过
冻结副本的verify.py继承同一契约。输出位置记入capture_manifest.json，发布干净源无需预建
空build目录来满足lint。

本次干净副本lint前后均不存在build目录，结果0错误0警告；引擎验证默认用户目录和显式
绝对目录创建成功，相对目录按预期退出1。该路径检查运行生产初始化代码后直接退出，未
启动世界/截图；日志见 `build/result_landscape/clean_output_contract/`。全项目validate另为
0错误0警告。此次只改辅助捕获输出契约，没有改生产界面或重拍视觉证据。

## 结果地图边界暗化隔离

总控在共享living_meadow shader新增 `boundary_fade=1.0`，默认保留战斗边界暗化。
本页 `result_flower_map.gd` 只对两层独立local ShaderMaterial设置0；没有改全局BloomField，
没有改2048世界尺寸、64×64格、32单元尺寸、位置/缩放、240灯圈或真实progress。
此轮未加入Scenery，也未补画地图外的花。

`build/result_landscape/boundary/{before,after}/` 为同冻结源、仅两处fade参数1→0的A/B。
每组9张：短时真实进度、3400格受控进度、全零4096格 × 三个尺寸；胜利标志均为受控注入。
`ab_integrity.json` 记录9对progress哈希全部相同、数组4096格、布局全部相同，唯一源码差异
为result_flower_map.gd，两轮源码stable且0引擎错误0警告。捕获辅助现在记录每张图的
`progress_sha256`（float32字节的hex字符串SHA256）和`progress_cells`。

全零图确认左右压暗和中央方块明暗断层消失；有花图底色连续，花格边界仍如实保留。测试
另核对结果两材质彼此独立、与战斗材质不共享，战斗材质未被改为0。严格原阈值比较仍FAIL：
修订后满装备胜利页MAE36.1346、SSIM0.38612、覆盖率100%；没有排除、配准、调色或阈值变更。
场景树石与参考植被、花型密度、真实进度形状仍属于独立未达标项，不由本轮边界修复替代。

## 草地结果复用真实场景布景

后续在独立1157文件源码快照中接入原 `stages/meadow/meadow_scenery.tscn`，确认后将结果页
候选原字节回写。只增加结果专属 `ResultMeadowScenery` 脚本与地图中的预制场景实例；共享
Scenery、世界场景和其他UI没有修改，也没有新绘制装备或布景素材。

61个原布景（包含22个低层石板路径）的源场景路径、局部Transform均与原场景完全一致。
原布景坐标范围x=-830..740、y=-760..690，未为了填满左右空地而重新摆放或复制装饰。
两个Field z=-3（Ground最终-4）、Scenery根z=0、石板保持-2，恢复实际世界的前后关系。
Scenery和Field共用(448,240)/0.234375显示变换；原世界灯位置0/半径240被换算为视口
(448,240)/56.25，再使用原Scenery光照算法刷新一次，随后没有周期process。

只在cave=false显示草地布景；cave=true隐藏，切回草地重新呈现。结果SubViewport本身具有
独立World2D；保存器省略默认资源字段，故不依赖序列化外观判断隔离。专项直接验证两个结果
实例与主视口的World2D对象和 `find_world_2d().space` RID均不同，布景碰撞体不进入主世界。

`build/result_landscape/scenery/{before,after}/` 保存九组实际引擎A/B：短时真实进度、
3400格受控进度、全零4096格各三尺寸。胜利标志受控注入，不能称为自然通关。
`ab_integrity.json` 中9对progress_sha256和布局记录全等，两轮源码stable，0引擎错误0警告。
唯一切换的源码为result_flower_map.gd/tscn（新适配脚本在两份快照中均存在，但before未使用）。
截图显示原树、石、灌木和路径，没有虚构地图外进度；64×64数据、world_size和boundary=0未变。

生产副本import、lint、8专项/112断言、两场景smoke、全项目validate均通过，0错误0警告。
新增专项覆盖所有布景来源/变换、实际物理空间隔离、一次性光照、草地↔洞穴切换及进度不变。
本轮只恢复真实布景，并未改善对批准原稿的严格指标：满装备胜利MAE36.1346→36.1437，
SSIM0.38612→0.38558，覆盖率100%，原阈值不变，严格视觉继续FAIL。
布景密度、比例与参考构图、花型和字体等差异仍需后续处理，技术检查不代表商业终验。


## 三状态底栏单项修订（2026-11-18）

只修改底栏：SavedLayout 将已保存提示和两个按钮放到同一横行；NoticeLayout 将失败/
可复活提示居中于装饰条，原错误说明完整保留在可滚动文本及 tooltip，未存储警示和
放弃奖励按钮保留。重试/返回等通过 get_action_control 返回当前可见按钮；静态节点
信号仍写在 tscn，独立图标/文字子节点 mouse_filter=IGNORE，复活次数为独立 1/1 徽章。
底栏文字仍用现有 Sans550，按钮26/24逻辑px，提示24逻辑px，详细错误12逻辑px。
标题字体/牌匾、统计卡、真实花海、装备5点和共享主场景没有修改。

状态切换前记录焦点归属，避免隐藏旧容器时Godot先清空焦点、随后无法定位新按钮。
新增真实Enter/鼠标事件、三状态焦点迁移、长错误与含方括号错误的文本转义验证。
原取消不退出、动作信号、地图/装备真实数据与图片导出悬停路径测试继续通过。

新素材仅 art/footer_icons.png 透明8图标表，来源 built-in image_gen，使用两张批准
失败/复活原稿作参考。原始alpha保留，AtlasTexture只引用区域，不修改图像像素；
完整prompt、来源路径、SHA、裁片坐标见 art/footer_icons_manifest.json。它是候选
插画素材，不替换批准原稿；共享资产登记由主控加入 docs/asset_licenses.md，Steam需披露AI。

证据位于 build/result_landscape/footer：before/ 与 after/ 均为当前景物版本的
3状态×3尺寸×短局真实进度/受控满装备共18张实际引擎截图。两轮来源独立冻结，
每轮source hashes稳定；18对progress_sha256一致、均4096格。三状态1672受控页
顶部744行逐像素完全不变。旧0178a66失败/复活截图继续仅为历史证据。
本轮seed42，短局静止360物理帧，结算状态仍由捕获程序注入；满装备样本3400格，
不能当成自然胜利或发布包证据。capture manifest记录当前可见的按钮和状态文本框。

隔离快照：lint、inspect_scene（15条静态连接）、9专项/135断言、独立场景烟测与输入fuzz、
全项目validate均通过，0错误0警告。生产副本同步后import、lint、9专项/135断言、
指定场景run也通过；生产全项目validate 91个场景、0错误0警告，完整日志见
build/result_landscape/validate.log。

严格全图仍FAIL：

| 状态 | 全图MAE前→后 | 全图SSIM前→后 | 底栏固定区MAE前→后 |
|---|---|---|---|
| 胜利 | 36.14374→34.59383 | .38558→.40350 | 39.12434→30.35972 |
| 保存失败 | 35.95625→35.18067 | .37383→.38655 | 41.94575→37.55992 |
| 可复活 | 35.88278→34.97047 | .37395→.38808 | 41.46563→36.30660 |

compare_{before,after}_{state}/ 保留tools/visual_compare.py的完整差异图、叠加图和报告。
局部区为原图[38,744,1599,174]（xywh），仅定位；全图零遮罩、无配准/调色、原阈值
不变。候选1/2/3也保留，candidate_2曾出现按钮icon居中覆盖文字，已用静态HBox内容
替换，禁止将其作为最终截图。final after/为最终。

剩余差异：现有按钮底板高光/边框仍比原稿均匀且亮，生成图标细节（尤其重试箭头颜色）
尚未精确一致，保存失败详细错误为功能需要保留的额外可读文本；装饰线/叶饰及字形
仍需后续精修。底栏专项完成不等于严格视觉通过，更不代表商业终验完成。


## 标题与牌匾单项修订（2026-11-18）

在独立3004文件快照中完成基线、Serif650单项、新牌匾/颜色/阴影组合与几何修订后，
完整验证再批量合入。只影响结果Title与TitlePlate及局部背板，正文仍使用现有Sans550，
底栏、统计卡、装备5点、地图及共享主场景不改。

字体采用Google Noto Serif SC修改子集，重命名Lantern Result Serif，仍选weight650；
不是Noto原版发行物。保留两种标题8个汉字及基本Latin，163888字节。fonts/保留OFL原文、
原字体/OFL SHA、来源URL、完整subset命令、fontTools4.68.0、name IDs 1/4/6/16重命名
和保留head时间戳策略。rebuild_subset.py两次独立构建字节一致，SHA为
6f4a7fcf083862754f91ae294f0eaea81561727cc84d9d63d747af2315df288b。
sources.json对victory/save_failed/revive实际标题逐字符断言cmap存在且非.notdef；
新增引擎测试再次验证实际Label绑定、字体家族、weight650、全部字符覆盖和正文原Font身份。
新本地化标题超出当前子集时必须扩充并重验，不能依赖静默回退。

新art/title_plates_v2.png是built-in image_gen候选，参考批准胜利/失败原稿，先生成
两条无字透明牌匾，再缩小灯笼；完整提示词链、原图/父输出/current SHA和Atlas区域见
art/title_plates_v2_manifest.json。第二次生成并非其它像素严格不变，未作此承诺。
原图和原哈希仍保留，未以新图替换参考。实际标题文字由Godot FontVariation渲染。
牌匾从整圈胶囊边框改为自由卷曲端和细底线；Title自身使用局部纵向渐变、1px细描边、
3px投影，胜利/失败使用独立材质配色。局部GradientTexture2D背板是实际场景的静态
装饰层，mouse_filter=IGNORE，参与整页比较，不是比较遮罩或对截图后处理。
最终日出expand_top=56；candidate_2的62虽然数值更低，但日出顶端过于贴边，未按分数
机械选择。灯笼保留标题上方间隔。

证据build/result_landscape/title：before/、font_only/、candidate_1/、candidate_2/、
after/、final/各18张引擎截图；final/是最终选择，after/是时间戳可重现后、日出位置
尚未收回的中间版本，不能混用。seed42，短局静止360物理帧与3400格受控满装备两类，
三状态标志均受控注入，不是自然胜利/发布包证据。原始1672×941严格比较不缩放；
1280×720、1920×1080另作布局观察。18对progress_sha256一致，三状态y>=154的
所有像素完全一致。字体单项并非三状态指标都提升，组合改动才有一致改善。

隔离候选验证：lint0错误0警告；validate91场景0错误0警告，编译shader；inspect15条
静态连接、Backdrop正确嵌套；10专项/158断言；独立场景run和输入fuzz smoke无诊断。

| 状态 | 全图MAE前→后 | 全图SSIM前→后 | 标题牌匾ROI MAE前→后 |
|---|---|---|---|
| 胜利 | 34.59383→33.51573 | .40350→.41173 | 48.31330→33.82055 |
| 保存失败 | 35.18067→34.13275 | .38655→.39552 | 39.65400→25.56692 |
| 可复活 | 34.97047→33.91765 | .38808→.39707 | 39.72510→25.57225 |

ROI为原图[456,0,760,154]（xywh），只作定位。compare_final_*保留完整差异/叠加/
分区报告；全图零排除、无配准/调色、原阈值不变，严格视觉仍FAIL。新牌匾卷曲形状、
叶片比例、日出/灯笼细节和逐笔压纹还未精确复现原稿；原框高光及背景也仍有差异。
字体650只是本轮验证后采用的改进组合，不代表用户已经批准新的字体/牌匾参考，
更不代表标题或全页严格视觉通过。共享asset_licenses与生成资产清单由主控登记。

生产一次性同步后import、lint、10专项/158断言、run再次通过；完整validate为92场景、
0错误0警告（主控同期新增场景计入该次扫描），没有将其当作视觉通过。

## 2026-11-18 统计卡尺寸与底色分项修正

从已合入标题版本重新冻结3589个文件，使用新基线，证据在
`build/result_landscape/statistics/`。before、geometry、geometry_fixed、color各18张：
两种受控数据集×三种状态×1280/1920/1672三种宽度。seed42与原捕获方法不变，
三状态仍由fixture注入，不是自然胜利或发布包截图。

几何修正为静态StatisticsMargin：左右10、上下0、最小高度120；内部Statistics
垂直从顶部收缩，保留下方装备和操作区的原位置。四卡使用独立stat_card.tres，
不修改地图框仍在使用的Inset；图标占位54→42，空Label字号30→1，数值22与
说明15保持不变。卡片圆角18→13、边框2→1、底部内边距5→6。geometry初版
继承主题上下各16的边距，导致整页漂移，已拒绝；geometry_fixed才是尺寸结论。
color在修正几何上仅将bg_color由约RGB(14,9,25)改为(41,21,42)，未改边框色。

| 状态 | 全图MAE基线→尺寸→底色 | 全图SSIM基线→底色 | 统计ROI MAE基线→尺寸→底色 |
|---|---|---|---|
| 胜利 | 33.51573→33.19503→32.39207 | .41173→.43312 | 34.82289→30.80429→20.74261 |
| 保存失败 | 34.13275→33.82641→33.07929 | .39552→.41604 | 33.71539→29.87674→20.51478 |
| 可复活 | 33.91765→33.61949→32.93240 | .39707→.41661 | 32.97106→29.23481→20.62522 |

严格比较使用原始1672×941参考，ROI=[884,148,730,172]仅用于诊断。所有报告全幅
零排除、不配准、不调色、不改阈值，仍为FAIL。比较图依次为原稿、基线、候选，
保留原像素裁片，仅帮助审阅，不作为全幅验收输入。36对尺寸/底色对照的4096格
进度哈希一致，18×2张截图统计区外变化均为0像素，其余可见控件边界一致，
每轮捕获期间源码哈希稳定。详见ab_integrity.json与compare_*差异/叠加报告。

卡片范围和底色更接近参考；平面底色仍缺少原稿纹理，单色细边缺少金色高光层次，
图标画法/比例、文字字形和阴影仍有差异。这不是统计卡或整页视觉通过。
本轮无新下载或生成素材。隔离候选lint0/0、validate92场景0错误0警告、10测试
158断言通过；单场景run无诊断，smoke/fuzz120帧28输入事件无错误/警告/孤儿。
inspect核对130节点、15静态连接与StatisticsMargin/Statistics下四卡嵌套正确。

生产同步后的import、10测试158断言、run和完整validate再次通过；生产validate为
93场景、0错误0警告（共享工作区同期新增场景），隔离候选为92场景。源码差异
仅结算场景、统计卡专用资源和本交接记录。

## 2026-11-18 恢复地图牌匾与灯术/灯芯分隔装饰

本轮只处理三个标题区。MapTitle增加无字金边牌匾和两侧叶片；ArtsTitle、WicksTitle
移除文字中的短横线，使用原result_parts.png里的长线与叶片AtlasTexture区域。
三个原Label继续保留原行占位（37/30/30），文字作为静态Caption子Label显示，
仅调整行内绘制位置/字号以接近原稿：地图标题x+21、y-1、字号27，灯术y-4.5、
灯芯y+8.5、字号23。没有修改地图、统计卡、装备槽或底栏的布局、进度或数值。

地图新素材art/map_title_plaque.png由built-in imagegen以原胜利稿为参考生成，
原始2112×745 PNG和alpha按字节保留。SHA256为
`0a9f7bf08c8f4dcf927996a8f378f5b2710431f35efb8f6404da3c5bb2b6e0c4`。
AtlasTexture取[128,226,1856,258]，运行时用于306×47.5逻辑像素的装饰矩形；
原生成文件、完整提示词、参考/复用素材哈希和区域见art/section_ornaments_manifest.json。
这是生产候选素材，不是新的批准参考；原稿与原始哈希没有替换。共享授权/生成
清单由总控登记。灯术/灯芯复用旧图，不新增第三方来源。

section_rule_fade.gdshader仅对实际UI分隔线的外端做alpha渐隐，两个材质控制方向；
静态self_modulate收敛原素材过亮的金色。它是游戏绘制的一部分，参与全幅比较，
不是对截图调色或比较遮罩。shader不读取屏幕纹理，不改写位置或游戏状态。

证据build/result_landscape/section_ornaments：before、candidate_1、candidate_2、
candidate_3各18张（两种受控数据集×三状态×1280×720/1920×1080/1672×941）。
本轮最终选择candidate_3。初版虽补齐结构，但位置偏差、过亮实线使指标回退，
已经拒绝；candidate_2校正行内位置和渐隐，candidate_3校正文字比例和牌匾高度。
所有截图来自Godot Compatibility/ANGLE实际渲染，seed42及原fixture方法不变；
三状态受控注入，不能当作自然胜利或发布包证明。

最终18对progress_sha256全部相等，每份4096格；三处标题区域之外0像素变化，
原有可见控件边界全部相等，基线与最终捕获期间源码哈希稳定。完整审计见
candidate_3_integrity.json。用于定位的ROI为地图[250,145,460,75]、灯术
[895,310,720,52]、灯芯[895,510,720,58]；全幅严格比较排除面积始终为0，
无配准、调色或阈值变更。局部对照图为原稿/基线/候选三行原像素裁片，只供审阅。

| 状态 | 全图MAE前→后 | 全图SSIM前→后 | 地图牌匾ROI MAE前→后 | 灯术ROI MAE前→后 | 灯芯ROI MAE前→后 |
|---|---|---|---|---|---|
| 胜利 | 32.39207→32.14681 | .43312→.44117 | 37.7893→32.0774 | 14.5293→12.2160 | 15.8128→13.3653 |
| 保存失败 | 33.07929→32.83070 | .41604→.42433 | 37.4870→31.5534 | 14.6440→12.4055 | 15.9429→13.4857 |
| 可复活 | 32.93240→32.68548 | .41661→.42513 | 37.2706→31.3094 | 14.9204→12.7491 | 16.2393→13.8076 |

严格视觉仍FAIL。装饰结构已恢复，但牌匾曲线/高光/纹理、叶片形状、字形与
阴影尚不一致；旧地图框顶边等差异保留。数据不同没有被用作视觉通过理由。

隔离验证：lint0错误0警告；validate94场景0错误0警告并编译shader；10项测试
158断言通过；独立运行无诊断；smoke/fuzz120帧28输入事件无错误/警告/孤儿。
inspect核对138节点、15静态连接及8个新节点的正确嵌套。run_gdscript额外读取
这8个节点的实际属性，全部mouse_filter=IGNORE、focus_mode=NONE；现有测试包含
键盘、手柄、真实鼠标、取消、三状态操作与焦点恢复检查，全部通过。

生产一次性同步后import、10测试158断言、run和完整validate再次通过；生产
validate为94场景、0错误0警告。未修改共享地图、卡槽、底栏或全局主题文件。
