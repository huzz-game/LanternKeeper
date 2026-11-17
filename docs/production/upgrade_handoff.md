# 批准参考升级界面 · 集成与验收

日期：2026-11-17。独立组件仅新增于 `ui/level_up/reference_upgrade/`。
未修改现有 NightShell、night_card、lantern_keeper 或共享素材授权登记。

## 接入契约

场景 `res://ui/level_up/reference_upgrade/reference_upgrade.tscn` 是全屏 Control，
process_mode ALWAYS，F6 可看到完整三卡构图。背后仅有 alpha=0.72 的深蓝蒙层，
没有烘焙战斗背景；接入后显示真实暂停战斗画面。暂停和恢复由控制器负责。

`fill(cards: Array[Dictionary], rerolls: int)` 填充最多三卡，隐藏不足三个的空位。
每次 fill 重置提交锁。卡字典字段：

| 字段 | 用途 |
|---|---|
| `art_id`（回退 `id`） | NightIcons 素材键；绝不能填选项数字序号 |
| `icon_texture` | 可选 Texture2D，优先于素材键 |
| `name`（回退 `heading`） | 真实名称；觉醒时由控制器传 choice.awaken |
| `description`（回退 `body`） | 真实升级说明，不拼生成图中的数值 |
| `level` | 将获得的真实等级；0 显示“新获得” |
| `kind` | `art` 蓝框、`wick` 紫框、`awaken` 金框与觉醒角标 |
| `recipe` | 真实配方/当前持有提示，建议 `_recipe_hint(choice).strip_edges()` |
| `available` | 默认 true，false 禁用卡片 |

当前内容没有独立稀有度字段，因此颜色表达已有升级类别，不虚构稀有度数值。
description 最多显示 3 行，recipe 最多 2 行，完整内容同时保留为 tooltip。
短中文实际数据适配；更长译文仍需单独本地化排版验收。

`command_requested(action: String, value: String)`：

- 选择卡片：`("upgrade", str(index))`，index 是 fill 输入数组位置 0–2。
- 重抽：`("reroll", "")`；剩余次数 <= 0 禁用，不自行扣次数。
- 跳过：`("skip", "")`。

一轮 fill 后只发一次提交意图，避免连续键击重复消费。若控制器拒绝操作或重抽失败，
应再次 fill 当前数据解除提交锁。隐藏层不发意图。`focus_default()` 默认聚焦首张
可用卡片，无可用卡则聚焦跳过；左右方向键切卡，向下到底栏，Enter/Space 使用原生
Button 行为。所有静态信号连接在 .tscn，UI 不写游戏状态、不直接读档或暂停。

F6 静态预览使用真实已有名称、说明和图标，但预览等级/组合不代表玩家当前状态。
集成控制器显示前必须 fill；勿叠加旧标题、旧按钮、旧卡片。

## 参考来源与哈希

| 文件 | SHA256 |
|---|---|
| `docs/gdd/images/ui_04_levelup_cards.jpg` | `EF4EF20BB534C36751EFC26E6157273666E94E070FF1FBCC86B3704C75DC1AFD` |
| `docs/reviews/2026_11_17_visual_direction/06_ui_feedback.png` | `32AED245FE4B593923330670825079E40CBE596771CA3C7A90171747502A41E1` |
| `art/upgrade_parts.png` | `70D05D0E601B469BD4123D5055A718FA8A75BFD0D9D4944E479143DFBBA8C008` |

第一参考是 1376×768 完整升级布局；第二参考使用左上三选一帧的觉醒角标与金框方向。
没有把任一整图当作可点击背景盖在游戏上。图标复用现有 NightIcons 与共享字体；
卷轴、蓝/金/紫框、骰子和跳过按钮来自本次内置 imagegen 编辑提取。

原始结果：
`C:/Users/wps/.codex/generated_images/01a1e97e-a59d-7f23-9cb5-24ff48a043a3/exec-157e1cc4-2bf7-40c4-b470-3407e1b7a595.png`。
已复制为仓库 `art/upgrade_parts.png`，1536×1024 RGBA；alpha 范围 0–254，
左上空白像素 alpha=0。保留原生 alpha，没有 Python 去背景或重绘。
6 个 AtlasTexture 区域单独引用素材；文字、等级、描述、配方、重抽次数均是真实节点。
授权总表由总控集中登记，Steam AI 生成内容问卷需包含此 UI 图集。

## 生成提示词

内置 imagegen，transparent_background=true，两张批准图作引用：

> EDIT reference 1 into a production UI parts atlas. Preserve its EXACT polished
> hand-painted warm golden metal corners, beveled wooden edges, blue/gold/purple
> enchanted card frame colors and scroll style; reference 2 reinforces same game
> visual design. Transparent alpha background. Wide canvas 1536x1024. Clean
> separated components with padding, nothing overlapping. TOP ROW: blank wide
> wooden ribbon scroll centered, approx x430..1100 y30..230, exactly like the 升级
> ribbon in reference but NO text. MIDDLE ROW: THREE equal vertical blank card
> panels at x75..475, x565..965, x1055..1455, y280..850. Left blue rare, middle gold
> awakened, right purple epic. Match reference 1 frame silhouette, gold corner
> caps, thick wooden trim, subtle matching outer glow. Card interior upper 60%
> dark softly shaded plain empty art well, name strip matching card color at
> 60..70%, lower 30% pale parchment plain empty text well. Gold card may have blank
> small gold upper-right badge but no writing. REMOVE all weapon icons, stars,
> diamonds, text, numbers, stats and sparks inside wells so real Godot controls
> can fill them. BOTTOM ROW: two separate small square wooden buttons with gold
> trim at x600..735 and x805..940 y875..1010: left simple ivory dice icon, right
> simple ivory skip double triangle icon. No text anywhere. No background scenery.
> Do not include title letters or copied game text. Entire outer background genuine
> transparent alpha, not a checkerboard painted into pixels. Sharp high quality
> edges and legible warm bevels. This sheet will be sliced into interactive controls,
> not displayed as full-screen mockup.

## 验证与差距

使用 Godot 4.7.2 console，所有启动均有超时与独立临时 APPDATA；未触碰用户存档。
总控批准的单次 import 完成后已通知释放导入窗口。

- 全仓静态 lint：0 error / 0 warning，`build/reports/upgrade_lint.json`。
- 本组件目录 validate：0 error / 0 warning，`build/reports/upgrade_validate.json`。
  根卡 Button 的空 text 是低等级提示，因为可读名称与说明由静态 Label 子节点显示；
  不属于配置 warning。没有隐藏引擎告警或降低检查级别。
- 3/3 测试、24 个断言通过，无 risky、timeout、non-test failure；
  `build/reports/upgrade_tests.json`。覆盖字段绑定、图标、等级、觉醒标、禁用/隐藏、
  重抽/跳过、数组不突变、防重复提交、fill 重置以及 UI 不擅自暂停。
- inspect_scene 核对 24 个场景记录、5 个外层静态按钮连接及继承卡的真实嵌套；
  `build/reports/upgrade_inspect.json`。卡内另有 4 个静态焦点/鼠标连接。
- 五个交互矩形无相互覆盖、无出屏，`build/reports/upgrade_layout.json`。
  该 headless 几何读回使用 dispatcher 默认视口；目标尺寸以下方渲染截图为准。
- 1376×768 与 1280×720 两种实际渲染：均 0 SCRIPT ERROR、0 warning，
  画面完整，标题、卡片、说明、按钮均可见。
- 实际方向键输入后，焦点从第一卡移至第二卡，第二卡发亮且出现“选择”标记。
  不含入场翻牌/飞行动效；总控可移植既有 flight 行为，但必须保持当前构图。

截图与报告：

- `build/reports/reference_upgrade.png`（1376×768）
- `build/reports/reference_upgrade_1280.png`（1280×720）
- `build/reports/reference_upgrade_focus.png` / `reference_upgrade_focus_1280.png`
- `build/reports/upgrade_capture_result.json` / `upgrade_capture_result_1280.json`

最后截图与第一批准参考按同尺寸进行全图严格比较，没有缩放/裁切/遮罩/放宽阈值：
`build/visual_acceptance/reference_upgrade/report.json`。
**结果 mismatch：MAE 42.17899450652051，SSIM 0.47180643842956954，覆盖率 100%。**

主要差距明确存在：F6 背后是空场景暗层，实际接入后才有真实战斗；图标、等级和配方
以真实内容代替参考中示意内容；木纹、金角局部轮廓和柔光不是原图逐像素复制；
字体为真实 Noto Sans SC 控件而非原图绘制字形。蒙层没有假背景、图集没有假文案。
当前交付是可集成的独立真实 UI，**尚未通过严格视觉验收**，不声称商业终验完成。

## 2026-11-18 五级宝石与覆盖层追加

`reference_upgrade_card` 现使用独立 `rank_pips.tscn` 的五个金色/棕色宝石。
金色数量来自实际下一等级；觉醒为五颗金色，透镜/回复类选项隐藏等级槽。
精确等级、完整说明和配方仍保留在卡片 tooltip 与无障碍文本中。
宝石来自内置 image_gen，以原升级稿为参考；原始透明 PNG 未改像素，
来源、完整提示、SHA 和 AtlasTexture 区域见 `art/rank_pips_manifest.json`。
静态场景默认展示两颗金色，编辑器与 F6 均有代表性构图。

3部件测试31断言、3场景fuzz、lint/validate零错误零警告、主场景300帧、
双尺寸实际卡与1/3/觉醒展示夹具通过；inspect核对五子节点及卡片嵌套。
早期截图夹具和追加测试因无类型数组调用失败，原日志保留，修正为
`Array[Dictionary]` 后重新执行通过。它们不是生产选择接口错误。

升级时隐藏战斗HUD的改动已在 `7b86c13` 完成，选择后恢复。
本轮真实种子1117的选项截图不是自然升级达成；等级夹具也没有授予玩法数据。
1280全幅对原稿显式等比letterbox比较为MAE45.01981、SSIM.38885、覆盖100%，
仍为mismatch。它包含不同卡内容/世界背景，不与历史F6图的指标混作改善幅度。
完整记录见 `../reviews/2026_11_18_upgrade_ranks/`。尚未恢复原稿的效果图标底签，
不能把五级信息和素材接入通过称作整页视觉通过。
