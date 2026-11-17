# 木金对话框主题

主题：`res://ui/theme/reference_dialog/reference_dialog.tres`

独立 F6 预览：`res://ui/theme/reference_dialog/preview.tscn`。预览中的结果数值是静态代表性文案，非通关证据；所有中文均为真实 Label/Button 文本。

## 宿主接入

在 NightShell 的 `.tscn` 增加 Theme ext_resource，并给 `Options`、`Pause`、`Result`、`Shop`、`Book` 五个根 PanelContainer 设置 `theme = ExtResource(...)`，使普通子控件继承它。不需要修改按钮连接、脚本或节点布局。不建议替换整个 NightShell 主题，以免影响已独立复刻的 HUD、选角、菜单和升级场景。

可选类型变体在节点中静态设置：

| 变体 | 用途 |
| --- | --- |
| `PrimaryButton` | ResumeButton、RetryButton 等主要动作；空白金色按钮背景 |
| `DialogTitle` | 标题 Label；30号暖金文字 |
| `DialogCard` | 商店多行购买卡；深蓝木框背景和浅金文字 |

`ui/night/night_card.tscn` 的根 Button 自带旧 `night_theme.tres`，会覆盖宿主继承。主线程若要让商店卡片一起统一，需在它的场景里把 theme 指向本资源，并设置 `theme_type_variation = &"DialogCard"`。本组件任务没有修改该场景。InputSettings 同样有自己的 Theme 与局部样式，单改 NightShell 不会覆盖；本任务未改键位页面。

## 边距和材质

- 面板九宫格采样边距为42px，用来保留原图圆角曲率；实际可见木边约20px，并不占用42px内容空间。
- 面板内容左右26px，与旧主题一致；上下32px，比旧24px各增加8px，防止标题压到圆角。Options 的滚动内容会少16px高度，固定返回按钮无需移动。若某个紧凑页面必须完全保持原高度，可在该页用局部 StyleBoxTexture 副本把内容上下改回24px，同时检查标题圆角处留白。
- 普通与主要按钮内容边距18/12px，与旧主题一致。按钮背景整体缩放，避免把带装饰的原图用错误九宫格挤成细线；推荐单行按钮高度≥48px。较高多行购买卡使用 DialogCard。
- 原图木框有柔和烘焙边缘阴影；焦点另加2px金线与3px柔光。焦点、悬停、按下、禁用状态均独立。没有加入粒子、脉动或改变点击行为。
- 字体继续复用 Noto Sans SC 的 night_font；面板正文浅金，木牌文字深棕，主要操作金底深棕，金色滑杆/进度条。

## 素材来源与验证

没有下载或新生图素材。读过 imagegen skill 后，确认现有无字生产图集足以复用，因此没有为这次主题另行生成图片。所有 AtlasTexture 都只引用既有 `ui/menus/reference_prepare/art/prepare_elements.png`：面板 `[52,480,210,204]`，木牌 `[1185,30,462,103]`，金按钮 `[1180,746,463,174]`。原图未修改；原图来源与哈希继续由 prepare/art/manifest.json 维护。

1280×720 独立预览截图：`build/visual_acceptance/dialog_preview.png`。对应 run_scenario 报告 `dialog_preview_result.json` 的 offscreen、zero_size、overlap 与非空截图门禁通过。最终代码检查与 inspect_scene 报告在同目录的 dialog_lint.json、dialog_validate.json、dialog_inspect.log。

这是按已批准生产部件统一的视觉主题。暂停、设置、结算、商店和图鉴缺少对应精确批准原稿，不能宣称像素一致；真实宿主页面接入后仍需重新截图确认布局、长文案及局部样式覆盖。
