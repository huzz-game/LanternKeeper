# 批准参考主菜单 · 集成与验收记录

日期：2026-11-17。所有运行时新增文件仅位于 `ui/menus/reference_main_menu/`。
没有修改 NightShell、lantern_keeper、共享 Theme 或 asset_licenses。

## 可集成场景与接口

- 场景：`res://ui/menus/reference_main_menu/reference_main_menu.tscn`
- 根类型 Control，完整锚点，process_mode ALWAYS；可直接 F6 运行。
- `command_requested(action: String, value: String)`，value 当前为空字符串。
- 四个真实 Button 的动作依次为 `prepare`、`shop`、`codex`、`settings`。
- 按 Input Map 的 `pause`（默认 Esc）发出 `quit` 意图；无直接退出游戏逻辑。
  批准参考只有四个底栏按钮，因此没有增加第五个偏离参考的退出按钮。
- `focus_default()` 将焦点放到出征按钮；方向键在底部按钮间切换，有可见金色焦点框。
- `present_profile(stardust: int, shards: int = 0)` 更新真实货币；碎片在货币提示中显示。
  F6 编辑器预览保留参考金额 `1,280`，集成控制器必须在显示页面时写入真实数据。
- 模型与所有货币修改仍属于应用控制器，此场景只发出意图。

集成时将本场景作为菜单页面，连接 command_requested 到现有控制器。
不要在上面继续叠加旧版菜单标题、左侧文字菜单或旧版 currency/status 标签。
退出隐藏页面时 `_unhandled_input` 通过 is_visible_in_tree 判定，隐藏状态不吞 Esc。

## 参考与资产来源

参考：`docs/gdd/images/ui_01_main_menu.jpg`，1376×768。
角色例外是用户已批准的 C 形象：`docs/gdd/images/hero_candidate_c.jpg`，
运行时复用 `entities/player/ah_ying/ah_ying.png`。此处未重新创造角色。

`ui/menus/village/village.png` 已查看，但构图、建筑密度与笔触不同，未用于本菜单。

两张生产素材均由本次内置 imagegen **编辑批准参考**生成，无外部下载：

| 文件 | 规格 | 用途 |
|---|---|---|
| `art/background.png` | 1679×937，RGB | 无角色、无标题、无按钮、无货币牌的纯环境背景 |
| `art/menu_elements.png` | 1679×937，RGBA | 透明标题、空金额木牌、播放/铁砧/书/齿轮部件 |

透明图集空白像素 alpha=0 已读取核验。图集通过 6 个独立 AtlasTexture 区域引用：
Logo、Currency 与四个按钮；没有把包含按钮的整图盖在真实 UI 上。
金额为实时 Label，标题为非交互图形标识。按钮贴图用 StyleBoxTexture，hover/pressed
由纹理调制产生；焦点边框为独立原生样式，未用简陋几何替代生产按钮美术。

原始生成结果路径：

- `C:/Users/wps/.codex/generated_images/01a1e97e-a59d-7f23-9cb5-24ff48a043a3/exec-cdd84717-7258-4214-83be-c0943bd54f74.png`
- `C:/Users/wps/.codex/generated_images/01a1e97e-a59d-7f23-9cb5-24ff48a043a3/exec-eeab48a7-c1fb-4eae-b098-5f9bb3d4449b.png`

资产已复制进仓库，运行时不依赖这些外部路径。共享授权登记由总控统一合并。

## 生成提示词

背景编辑（transparent_background=false）：

> Precise production extraction edit, not a redesign. Edit this approved 1376x768
> game menu reference into its CLEAN BACKGROUND PLATE ONLY. Preserve the exact
> landscape framing, palette, thick dark cartoon outlines, smooth hand-painted
> shading, star locations, tree at far left, grassy foreground ledge with luminous
> mint leaves and pink flowers, and the same small floating village islands and
> bridges on the right. Remove ONLY: the entire large gold Chinese title and
> attached decorative title lantern at top center; the green-cloaked human
> character and their handheld lantern at left; all four menu button frames and
> symbols along the bottom right; the currency badge and numbers at top right.
> Reconstruct the obscured sky/grass naturally in precisely those areas. Keep the
> grassy foreground ledge at lower left and preserve clear sky where the title
> was. Do not add objects, buildings, new characters, UI panels, letters, text,
> numbers, or logos. Final image must be the same composition and aspect ratio as
> the reference, suitable as a static background under separate real Godot controls.
> Save the high-resolution image locally.

部件编辑（transparent_background=true）：

> Precise UI asset extraction, not redesign. Extract ONLY the existing game UI
> elements from this approved menu into one transparent PNG at the same relative
> locations and same wide aspect ratio. Preserve pixel-perfect proportions, warm
> wood bevels, dark brown outlines, gold highlights and shadows, charming
> hand-painted cartoon look. Keep these exact six separate isolated elements:
> 1) top-center gold Chinese title reading exactly 灯守 with the same decorative
> hanging golden lantern to its right, 2) top-right wood currency pill badge
> including small flame icon but REMOVE the number 1,280 and leave its interior
> blank, 3) bottom gold wide rounded Play button including dark triangular play
> icon, 4) next small wood anvil button, 5) next small wood book button, 6) next
> small wood gear button. Everything else must be fully transparent: remove ALL
> background, sky, stars, grass, village, trees, butterflies and the human character
> and human's lantern. Retain the UI's natural compact shadow/edge antialiasing with
> alpha. No new text or shapes. Do not move any item relative to the 1376x768
> reference frame: title occupies x 480..1045 y 82..320, currency x 1140..1350
> y 25..100, play x 698..961 y 612..733, anvil x 974..1093 y 610..733, book
> x 1097..1218 y 610..733, gear x 1220..1343 y 610..733. Make the output genuinely
> transparent, not a checkerboard drawing. This sheet will be split into separate
> real functional Godot UI controls with AtlasTexture regions.

## 工程验证

- 完成一次与总控协调过的有 120 秒超时限制的 import。
- 全项目静态 lint：0 error / 0 warning。
- 本目录 `validate_project --project-subpath res://ui/menus/reference_main_menu
  --warnings-as-errors`：0 error / 0 warning。
- `inspect_scene` 核对 11 个节点及 4 条静态 pressed connections，父子路径正确。
- 本目录专项测试：2/2 通过，18 个断言，0 orphan；覆盖四按钮意图、默认焦点、货币刷新、
  Esc 意图、隐藏后不响应。所有测试和截图都使用临时 APPDATA，不读取真实玩家档案。
- 1376×768 与 1280×720 渲染截图均非空；Actions UI report 各自 0 overlap/offscreen/zero_size。
- 1376 捕获的结构化运行诊断 0 error / 0 warning；1280 捕获有两条退出期资源引用说明
  （runner 归为 info），没有脚本错误或布局错误。

报告：`build/reports/reference_menu_validate.json`、`reference_menu_tests.json`、
`reference_main_menu_tree.log`、`reference_menu_1376_result.json`、
`reference_menu_1280_result.json`。可重放场景脚本在本目录 `preview_scenario.json`。

## 视觉验收：尚未达到像素严格匹配

运行截图：`build/reports/reference_main_menu.png`，1376×768。
键盘焦点截图：`build/reports/reference_main_menu_focus.png`。
第二分辨率：`build/reports/reference_main_menu_1280.png`。

使用 `tools/visual_compare.py` 对批准原图与同分辨率实机截图做**全图比较**，
未缩放原图、未配准、未裁剪、未遮罩、未降低阈值：

- 结论：**mismatch / passed=false**。
- MAE：20.61839432432978（通道范围 0–255）。
- SSIM：0.7052677268625049。
- 比较覆盖：100%。
- 报告及差异图：`build/visual_acceptance/reference_main_menu/`。

已匹配宏观构图、标题/货币位置与底部木质按钮；仍存在生成背景的树叶/星点/云层/建筑
局部重绘、按钮和标题描边细节变化、批准 C 角色替代原图绿色角色、金额字体笔画差异。
**本场景是可运行的参考对齐实现，不能称为严格视觉验收通过，也不能据此宣称全游戏完成。**
要逐像素一致，需要原设计的分层源资产，或进一步局部编辑后重新比较；不能通过放宽
验收阈值或把整张目标图盖到游戏里来掩盖差异。
