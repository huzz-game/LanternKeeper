# 素材来源与商用授权登记表（Asset Licenses）

> 依据 `AGENTS.md` 第 2 节与第 8 节，所有入库音频、美术与字体素材均在此登记来源、生成工具与商用授权信息。

## v0.5 新增登记（2026-11-17）

### PixelLab 备用素材实验（2026-11-17）

`docs/reviews/2026_11_17_pixellab_samples/` 保存用户授权生成的评审样本：
MiniMax H3 阿萤待机动画（16 张生成帧与 1 张输入帧）、两套地形过渡图集、
32 张独立地面变体，以及三张地图布局与预览。来源为用户 PixelLab 账号，
动画输入来自本项目已有 `entities/player/ah_ying/ah_ying.png`。
工具、任务 ID、提示词、原始输出、验证和评审限制见该目录的 `manifest.json`。
本批仅作备用评审，未替换运行时素材。2026-11-17 已补充核验官方公开服务条款，
当前核验及后续完整动画包登记见 [PixelLab 资产记录](licenses/pixellab_2026_11_17.md)。
该核验不等于核验账号订阅状态；发行时如实披露 AI 内容。

地图 ZIP 的 `map-composite.png` 当前为服务端 1×1 占位图，不能当作已导出的完整地图；
当前实际渲染保存在 `*_preview_0.png`，可复现绘制指令保存在 `*_layout.json`。

| 路径 | 来源 | 授权/记录 |
|---|---|---|
| `entities/player/ah_ying/ah_ying.png` | 本轮 OpenAI imagegen 输出，阿萤 C 方案 | AI 生成图像；来源标识和生成方向见 `docs/v0_5_asset_generation.md`；发行时如实披露 |
| `entities/player/ah_ying/lantern_friends.png` | 本轮 OpenAI imagegen 输出 | 同上；Godot AtlasTexture 切片，不引入外部角色素材 |
| `entities/enemies/shadows/shadows.png` | 本轮 OpenAI imagegen 输出 | 同上；8 帧图集 |
| `stages/meadow/ground_atlas.png` | 本轮 OpenAI imagegen 输出 | 同上；4 区块地面图集 |
| `ui/menus/village/village.png` | 本轮 OpenAI imagegen 输出 | 同上；菜单背景 |
| `assets/audio/music/flowers_at_dawn.wav` | 本项目编写曲谱，以仓库 MIT 工具合成 | 曲谱见 `tools/audio/flowers_at_dawn.json`，无外部录音采样 |
| `assets/fonts/noto_sans_sc/noto_sans_sc.ttf` | [Google Fonts / Noto Sans SC](https://github.com/google/fonts/tree/main/ofl/notosanssc) | SIL Open Font License 1.1；原文随字体保存在 `ofl.txt`，随分发包保留 |
| Godot Windows runtime | [Godot 4.7.2 官方发布](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) | MIT 与其第三方组件许可；原文在 `docs/licenses/` 并随分发包保留 |

## MiniMax 动画试样（2026-11-17）

| 路径 | 来源 | 授权/记录 |
|---|---|---|
| `docs/reviews/2026_11_17_pixminimax/` | 阿萤现有手绘原图，经 PixelLab `animate_image_pixminimax`（接口标注 MiniMax H3）生成待机动画 | 仅评审试样，未接入运行时；17 帧透明 PNG（含输入首帧），256×256；消耗 2 次生成额度。任务 ID、提示词、预处理、预览速度与验证记录见同目录 `manifest.json`、`request.json`。本次未重新核验服务商商用条款；不以生成成功作为授权结论 |

以下为既有资产登记，保留原记录。它们的账号授权描述来自既有项目文档，本轮未重新核验。

## 1. 背景音乐（BGM）

2026-11-18 补充公开条款核验：Google 官方帮助页的
[AI Plus / Flow Music Starter](https://support.google.com/googleone/answer/16882689?hl=en)、
[AI Pro / Flow Music Plus](https://support.google.com/googleone/answer/14534406?hl=en) 与
[AI Ultra / Flow Music Member](https://support.google.com/googleone/answer/16286513?hl=en)
权益均列出“Commercial use rights”。[Flow Music 条款入口](https://flowmusic.app/terms)
当前重定向到 Google 通用服务条款。这里核验的是公开产品权益；下表两首母带生成时的
账号套餐、生成日期与适用条款仍未从账号凭据独立核验，因此不把“账号自有项目生成”
等同于已经完成逐曲商用授权核验。本次不改变音频文件或原始来源记录。

| 工程内路径 | 原始母带存档（`.gdignore`） | 来源与生成模型 | 风格与参数 | 授权与披露说明 |
|---|---|---|---|---|
| `res://assets/audio/music/sanctuary_theme.wav` | `assets/_source/flowmusic/lantern_in_the_abyss_take1_90bpm.m4a` | Google Flow Music (`https://www.flowmusic.app`, Lyria 3.5) — 项目 `DemoGame` (`Lantern in the Abyss - Take 1`) | 90 BPM 哥特暗黑大提琴与模拟合成器低音，截取 16 小节（42.67s）等功率交叉淡化无缝循环 WAV（`LOOP_FORWARD`） | 账号自有项目生成；Steam 上架时在 AI 披露问卷勾选“预生成音频资产” |
| `res://assets/audio/music/abyss_battle_theme.wav` | `assets/_source/flowmusic/lantern_in_the_abyss_take2_115bpm.m4a` | Google Flow Music (`https://www.flowmusic.app`, Lyria 3.5) — 项目 `DemoGame` (`Lantern in the Abyss - Take 2`) | 115 BPM 高燃深渊工业合成器与低音提琴律动，截取 20 小节（41.74s）等功率交叉淡化无缝循环 WAV（`LOOP_FORWARD`） | 同上 |

## 2. 战斗与交互音效（SFX）

| 工程内路径 | 用途 | 合成预设与种子 | 时长与响度 |
|---|---|---|---|
| `res://assets/audio/sfx/shoot.wav` | 守夜光弹 / 圣银十字发射 | `make_sfx.py preset=shoot, seed=11` | `0.13s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/hit.wav` | 命中/受击反馈（含 Sub-Bass 重击层） | `make_sfx.py preset=hit, seed=23` | `0.13s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/pickup.wav` | 拾取火种/宝箱与 UI 确认 | `make_sfx.py preset=coin, seed=37` | `0.41s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/level_up.wav` | 升级与超武合成四阶琶音 | `make_sfx.py preset=powerup, seed=41` | `0.65s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/flare.wav` | 爆燃驱暗 / 点燃圣火盆低频轰鸣 | `make_sfx.py preset=explosion, seed=53` | `0.72s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/boss_alert.wav` | 首领降临警报 | `make_sfx.py preset=alarm, seed=67` | `0.85s`, `-1.0 dBFS` |

## 3. 2D 哥特像素美术资产（Pixel Art Sprites & Tiles）

> 由已订阅的 **PixelLab（Tier 2: Pixel Artisan，`pixen` 模型）** 与 `godot` 技能 `draw_image` 生成，自有商用授权。

| 工程内路径 | 尺寸 | 用途 |
|---|---|---|
| `res://entities/player/player_sprite.png` | 48×48 | 提灯守夜人主角精灵 |
| `res://entities/enemies/slime/slime_sprite.png` | 36×36 | 腐化史莱姆精灵 |
| `res://entities/enemies/shadow_bat/shadow_bat_sprite.png` | 36×36 | 影翼蝙蝠精灵 |
| `res://entities/enemies/gloom_wisp/gloom_wisp_sprite.png` | 36×36 | 噬光幽魂精灵 |
| `res://entities/enemies/abyss_herald/abyss_herald_sprite.png` | 40×40 | 深渊传令官精英精灵 |
| `res://entities/enemies/dusk_colossus/dusk_colossus_sprite.png` | 64×64 | 首领·暮光巨像精灵 |
| `res://entities/enemies/night_archbishop/night_archbishop_sprite.png` | 64×64 | 终局首领·永夜大主教精灵 |
| `res://entities/projectiles/lantern_bolt/lantern_bolt_sprite.png` | 24×24 | 守夜光弹投射物精灵 |
| `res://weapons/cinder_orbit/cinder_blade_sprite.png` | 24×24 | 余烬星轨环刃精灵 |
| `res://entities/projectiles/solar_cross/solar_cross_sprite.png` | 28×28 | 圣银回旋十字投射物精灵 |
| `res://entities/pickups/ember/ember_sprite.png` | 24×24 | 灵魂火种拾取物精灵 |
| `res://entities/pickups/chest/relic_chest_sprite.png` | 36×36 | 圣物宝箱精灵 |
| `res://entities/pickups/brazier/brazier_sprite.png` | 16×16 | 战场机关·守夜圣火盆精灵 |
| `res://stages/graveyard/graveyard_tile.png` | 64×64 | 静默墓园无缝石板地砖 |
| `res://stages/graveyard/tombstone_prop.png` | 40×40 | 静默墓园苔藓古墓碑装饰 |
| `res://stages/abyssal_ruins/abyssal_tile.png` | 64×64 | 深渊回廊黑曜石裂隙地砖 |
| `res://stages/abyssal_ruins/obelisk_prop.png` | 40×40 | 深渊回廊奥术方尖碑装饰 |
| `res://components/light_radius/lantern_glow.png` | 128×128 | 提灯径向暖光晕贴图 |

## 原稿 UI 还原生产资产（2026-11-17）

| 工程路径 | 来源与用途 | 来源记录 |
|---|---|---|
| `ui/menus/reference_main_menu/art/*.png` | 本轮 OpenAI imagegen 编辑已批准主菜单参考，背景与透明控件图集 | `docs/production/main_menu_handoff.md` |
| `ui/menus/reference_prepare/art/*.png` | 本轮 OpenAI imagegen 编辑已批准选角参考，背景与透明控件图集 | `docs/production/prepare_handoff.md` 与同目录 art/manifest.json |
| `ui/level_up/reference_upgrade/art/*.png` | 本轮 OpenAI imagegen 编辑已批准升级参考，透明三色卡框与按钮图集 | `docs/production/upgrade_handoff.md` |

所有生产 PNG 的 SHA256 见 `docs/production/generated_ui_manifest.json`。无外部素材下载；
参考来自项目既有批准设计，生成提示及输出出处保存在上述交接记录。发行时如实披露
预生成 AI 图像；此登记记录来源，不声称所有参考与实机已经逐像素一致。

## 俯视世界生产资产（2026-11-17）

新版地表实际使用 PixelLab 生成的土壤纹理，小岩石地标使用 PixelLab 生成素材并带碰撞。
树木、灌木、岩石组和六种平石来自本轮 OpenAI imagegen 的分离生产图集。
运行时路径、生成任务、原始输出、提取记录及碰撞约定见
[世界素材来源](production/world_view_assets.md)。角色与敌人继续使用已登记的 PixelLab 动画库。
该登记不把历史地图评审样本或未接入图集称为当前地图，也不代表实机视觉已通过。

## 横版设置、结算与低矮植被追加（2026-11-17）

| 工程路径 | 来源与用途 | 来源记录 |
|---|---|---|
| `ui/menus/reference_options/icons/*.svg` | 项目自行编写的设置图标、开关与滑块；背景、框体与木质按钮复用已登记生成图集 | `docs/production/reference_options_implementation.md` |
| `ui/menus/reference_options/icons/toggle_glow.svg` | 项目原创分层透明描边，供开启状态的柔光；无外部下载或生图素材 | 同上，材质单变量试验与提交 `a5abca2` |
| `ui/menus/reference_options/art/settings_wood_button.png` | OpenAI imagegen 按批准设置稿生成独立透明空木按钮，替换原图集含留白裁片 | 同目录 `settings_wood_button_source.json` |
| `ui/common/window_close/window_close.svg` | 项目自行编写的共用金色关闭图标 | 同上；交互依据 `docs/production/ui_navigation_rules.md` |
| `ui/run_end/reference_result/art/result_parts.png` | OpenAI imagegen 从批准的结算状态参考生成透明生产部件；装备身份仍复用原有图标 | `ui/run_end/reference_result/art/manifest.json` 含参考及输出哈希、原始输出位置、提示词 |
| `ui/run_end/reference_result/art/stat_icons.png`、`slot_outline.png` | OpenAI imagegen 分离统计图标和透明空框，修复原裁片带不透明底板的问题 | 同目录 `transparency_revision.json`；未替换装备图标 |
| `ui/run_end/reference_result/art/footer_icons.png` | 2026-11-18 OpenAI built-in image_gen，按已批准保存失败/可复活参考生成透明8图标，供结算底栏动作与状态使用 | 同目录 `footer_icons_manifest.json`，含提示、区域、原始输出及SHA；原始输出 `exec-dcecbbdb-3e97-46d4-80ac-77d9a2b82316.png` |
| `stages/meadow/ground_cover/low_leaves_*.png` | OpenAI imagegen 生成两种低矮叶簇；运行图仅作透明边界裁切、等比缩放与图集拼装 | `assets/_source/openai/low_leaves/provenance.json`、`prompts.json` |

这些追加来源不是新的第三方素材包。低矮叶簇来自 imagegen；PixelLab 的土壤、岩石、
角色和敌人仍实际接入，不能将叶簇误记为 PixelLab 输出。来源登记与严格视觉验收分别记录。

PixelLab 商用来源复核（2026-11-18）：[官方服务条款](https://www.pixellab.ai/termsofservice)
页面标注更新于2026-10-30；第1.3、3.3条允许生成输出用于商业项目及修改、分发，
禁止未经许可用于训练其他模型。这里记录服务对输出用途的许可，不以服务许可代替
项目各素材的输入来源登记。底栏追加图标仍归类为预生成AI图像，发行披露保持一致。


### 2026-11-18 结算标题追加

- `ui/run_end/reference_result/art/title_plates_v2.png`：OpenAI built-in image_gen生成及编辑的透明空白牌匾，原始输出 `exec-933a0640-aa04-43b9-8701-4be2ab70d02c.png`；同目录 `title_plates_v2_manifest.json` 保留提示、父输出、原稿和输出SHA。字由实际Godot字体渲染。
- `ui/run_end/reference_result/fonts/result_title_serif.ttf`：Google Noto Serif SC 的修改子集，重命名 **Lantern Result Serif**，SIL OFL 1.1；授权原文 `fonts/ofl.txt`。`fonts/sources.json`、`fonts/README.md`、`fonts/rebuild_subset.py` 保留上游链接、源字体SHA、fontTools版本、可重现命令及三状态实际标题字符覆盖。修改后SHA为 `6f4a7fcf083862754f91ae294f0eaea81561727cc84d9d63d747af2315df288b`，163888字节，仅用于结算标题；正文保留原Noto Sans SC。

### 2026-11-18 升级卡等级宝石

- `ui/level_up/reference_upgrade/art/rank_pips.png`：OpenAI built-in image_gen，
  以已批准的 `docs/gdd/images/ui_04_levelup_cards.jpg` 为参考生成透明金色/棕色菱形。
  原始输出 `exec-abdebb05-bf7a-4303-b578-9b2acf9ded1c.png` 字节保持不变；
  两个 AtlasTexture 仅引用各自区域，不修改 PNG 像素。完整提示、原稿/输出 SHA、
  透明度和图集坐标保存在同目录 `rank_pips_manifest.json`。
  这是预生成 AI 界面素材，按项目已有 AI 内容披露规则登记。

### 2026-11-18 头像锁与结算小牌匾

- `ui/menus/reference_prepare/portrait_lock.svg`：项目内原创、AI 编写的矢量锁图标，
  无外部素材下载或生图服务调用。SHA256
  `404ea98e776d97a5936a081558a57680a0716065907ee1344c0d16b0cad128c1`；
  来源记录在该目录 `checks/evidence/2026_11_18/summary.json`。
- `ui/run_end/reference_result/art/map_title_plaque.png`：OpenAI built-in image_gen，
  参考已批准胜利稿生成的无字透明“本夜花海”牌匾；原输出
  `exec-e23208e2-83fe-4abc-a87f-b042260444d8.png`。
  原稿/输出SHA、完整提示和图集区域见同目录 `section_ornaments_manifest.json`。
  灯术/灯芯叶片分隔装饰复用此前已登记的 `result_parts.png`。

### 2026-11-18 升级重抽次数圆牌

- `ui/level_up/reference_upgrade/art/counter_medallion.png`：OpenAI built-in imagegen，
  以已批准升级稿中的小圆形次数牌为参考生成无字透明棕金圆牌。
  原始输出 `exec-908b15cd-d752-426a-85c6-524e31d74614.png` 字节保持不变，
  SHA256 `7743bd53dc794d519624e40f0f8f8fe70d661041bc3a4a30b332a8bd771d2c49`。
  同目录 `counter_medallion_manifest.json` 保存完整提示、参考 SHA 和图集区域。
  AtlasTexture 只引用原图区域，真实剩余次数由 Godot 字体渲染；这属于预生成 AI
  界面素材。来源登记和局部验证不代表原稿与完整实机画面的严格一致性已经通过。

### 2026-11-18 结算花海金属边框

- `ui/run_end/reference_result/map_frame/art/*_rgb.png`：从项目已批准的 AI 界面原稿
  `docs/production/reference/result_victory_landscape_proposal.png` 原样裁取八段 RGB，
  原稿 SHA256 为 `fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`。
  本次没有重新生图、调色或重绘原稿像素，也未下载新的第三方素材。
- 同目录八张 `*_coverage.png` 是项目另行绘制的几何轮廓覆盖率，不是从原稿恢复的
  alpha。原稿为 RGB；深铜色金属面保留，着色器按覆盖率过滤边缘。角部原生比例保留，
  直边仅沿长度方向延展；继续使用原有 3px 阴影，未采用重建阴影或诊断 cutout。
- 原稿坐标、轮廓、生成脚本及来源证据见
  [离线来源记录](reviews/2026_11_18_result_mapframe_prepare/offline/contours.json)；
  生产文件 SHA、引擎生成 UID、四帧精确回归与八帧集成验证见
  [生产门禁归档](reviews/2026_11_18_result_mapframe_production_gates/README.md)。
  按既有预生成 AI 内容规则披露。这次仅接受地图边框局部修正，完整页面严格视觉门禁仍未通过。

### 2026-11-18 结算保存花海图按钮

- `ui/run_end/reference_result/photo_button/art/photo_icon.png`：从已批准的 AI 界面原稿
  `docs/production/reference/result_victory_landscape_proposal.png` 的 `(375,714,49,42)`
  区域保留原始 RGB，叠加项目另行绘制的几何覆盖率 alpha；不是恢复原始透明图层。
  原稿 SHA256 为 `fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`；
  图标 SHA256 为 `f7ec59a647187fca6553bed87f37708a15a1520e2853c83a1f7941aac66daca2`。
  采用原稿像素的版本没有重新生图或下载第三方素材；未采用先前被拒绝的生图候选。
- Photo 局部字体资源复用既有 Noto Sans SC 与 weight550，只设置本按钮字号和基线，
  不替换全局字体。图标导入保留 `process/fix_alpha_border=false`，导入 RGBA 已核对一致。
- 来源及轮廓见 [原稿图标记录](reviews/2026_11_18_result_photo_icon_direct/README.md)，
  五个资源文件、四态双尺寸输入/导出验证及所有失败链路见
  [Photo 最终候选](reviews/2026_11_18_result_photo_final_candidate/README.md)。
  按既有预生成 AI 内容规则披露。本次只接受 Photo 局部修正；完整页面严格原稿比较仍未通过。


### 2026-11-18 v0.6 战斗 HUD 底座、平级升级卡框、灯桩结界图标与流派小徽章

- `docs/production/reference/combat_v0_6_target.jpg`、`docs/production/reference/upgrade_v0_6_target.jpg`：
  经用户审阅确认的 v0.6 战斗界面与升级选卡 16:9 预期目标稿（AI 预生成静态参考图；原 `combat_target.png` 及其哈希在同目录完整保留）。
- `ui/night/art/hud_v0_6.png`、`ui/common/rich_tooltip/art/tooltip_frame.png`、
  `ui/level_up/reference_upgrade/art/card_frames_v0_6.png`、`assets/vfx/icons/beacon.png`、
  `assets/vfx/synergy_badges.png`：基于用户确认的 v0.6 视觉方向由内置 `image-generator` 预生成静态图像并经离线扣图与既有 `reference_hud.png` 顶部经验条/暂停钮/右下技能钮合成；不含任何第三方受版权保护素材，Steam 发行时统一纳入预生成 AI 图像内容披露范围。
- `ui/common/build_dock/art/build_dock_panel.png`：从项目内已登记的 `ui/night/art/hud_v0_6.png` 底座区域离线裁切并补齐下沿胡桃木包边生成的选卡构筑预览底座切片，未引入外部或新生成素材。

### 2026-11-18 Google Flow Music（Lyria 3.5）分场景 BGM 与合批切片音效库

由用户本人的 **Google Flow Music (`flowmusic.app`, Lyria 3.5 纯器乐模式)** 会话 `0720123e-a7a3-40bb-adb6-1485ec8bd772` 生成，并经离线节拍对齐无缝循环处理与瞬态过零切片生成：

| 工程内路径 | 来源曲目 ID | 规格与用途 |
|---|---|---|
| `res://assets/audio/music/bgm_menu.wav` | `0b2a5701-9f26-4168-8c66-cd99cff20672` | 85 BPM 钢片琴/竖琴夜林序曲（主菜单循环 BGM，QOA 压缩） |
| `res://assets/audio/music/bgm_village.wav` | `b3bbb208-b298-4b65-8cd3-7de67c9a7803` | 96 BPM 木吉他/木笛温暖营地曲（萤乡/整备/图鉴循环 BGM，QOA 压缩） |
| `res://assets/audio/music/bgm_meadow.wav` | `1141103a-e196-4a50-950c-d519858d024b` | 128 BPM 轻快拨弦奇幻战斗曲（萤火草坡战斗循环 BGM，QOA 压缩） |
| `res://assets/audio/music/bgm_crystal.wav` | `9f56e558-4578-448a-bb96-8b908d145c19` | 132 BPM 琉璃马林巴地底战斗曲（晶石洞战斗循环 BGM，QOA 压缩） |
| `res://assets/audio/music/bgm_boss.wav` | `ca99dc69-db7a-4875-988a-76005c7a9843` | 148 BPM 急促弦乐战鼓首领决战曲（夜魇首领战循环 BGM，QOA 压缩） |
| `res://assets/audio/sfx/{ui_hover,ui_click,card_select,card_reroll,level_up,awaken}.wav` | `ceab6837-0bfa-4908-98fb-632021a21647` | 从合批 UI 音轨离线瞬态检测裁剪：悬停轻拂、按钮点击、选卡清脆定音、木骰重抽、升级琶音、超武觉醒与契机钟鸣 |
| `res://assets/audio/sfx/{wpn_firefly,wpn_beacon_stake,wpn_beacon_loop,wpn_pulse,wpn_star,wpn_prism,wpn_dandelion,hit,shield_break,player_hurt}.wav` | `a1a023a8-c4b3-40a5-8ebf-a609c894beef`（辅以 UI 泛音层叠） | 从合批战斗音轨离线瞬态裁剪：萤弹、灯桩落点、灯桩成圈净化、光脉冲击、回旋星破空、光棱折射、星絮爆散、怪物受击、破盾碎裂与角色受击 |

Steam 商店问卷与发行说明中统一纳入预生成 AI 音乐/音效披露范围。

### 2026-11-18 萤乡与书屋横版 UI 生产资产追加

- `docs/production/reference/village_v0_6_target.jpg`（SHA-256 `d00f46aac448340d8dbafb35d8f0d0f24844a1a8c95c7fbed83d207fc2d97bf2`）、
  `docs/production/reference/codex_v0_6_target.jpg`（SHA-256 `8efc46801f1efd63e5d730ec81a915f280ed29a49e4c41ab6ba7e831a1847cb4`）：
  经用户审阅批准的萤乡与书屋 16:9 横版界面目标稿（内置 `image-generator` 生成）。
- `ui/menus/reference_village/art/{village_shell_clean.png,building_illustrations.png}`、
  `ui/menus/reference_codex/art/{codex_book_clean.png,tactical_inset.png}`：
  基于上述批准目标稿生成的无字透明胡桃木外框、8 座建筑微缩插画图集与对开皮质书册图集，完整提示词与 SHA-256 记录见各自目录下的 `art/manifest.json`。

### 2026-11-18 PixelLab AI 原声器乐全量重制音频库（替换全部旧版代码合成音与低采样压缩音）

由已订阅的 **PixelLab MCP（Tier 2: Pixel Artisan，`create_music` + `make_music_loop`，48kHz 双声道原声器乐 AI 模型）** 全新生成，**0 代码合成**（彻底废止并替换原 `make_sfx.py` 波形合成音与 `flowers_at_dawn.json` 代码合成曲），原始 48kHz 母带归档于 `assets/_source/pixellab/audio_2026_11_18/`（含 `manifest.json` 逐文件切片区间与 SHA-256），工程内统一采用 `44,100 Hz` 16-bit 无损 PCM（`compress/mode=0`）导入：

| 工程内路径 | PixelLab 曲目/母带 ID | 器乐编制与用途 |
|---|---|---|
| `res://assets/audio/music/bgm_menu.wav` | `1abf2576-5040-4c30-8fe0-03d559bcc9bc` | 86 BPM 钢片琴 + 音乐会竖琴 + 温暖独奏大提琴（主菜单无缝循环 `30.93s → 81.73s`） |
| `res://assets/audio/music/bgm_village.wav` | `71429a3e-eab7-4b4c-852b-45e71e657b27` | 96 BPM 尼龙木吉他 + 木笛 + 原声贝斯（萤乡/书屋/整备页无缝循环 `35.29s → 96.46s`） |
| `res://assets/audio/music/bgm_meadow.wav` | `3e39c371-4887-48c5-bd05-4a0a2ad0222e` | 124 BPM 弦乐拨奏 + 木制马林巴 + 长笛小提琴（萤火草坡战斗无缝循环 `38.59s → 109.43s`） |
| `res://assets/audio/music/bgm_crystal.wav` | `8aa09da1-d6eb-41d5-853f-cbc19d211815` | 128 BPM 琉璃马林巴 + 钢片琴 + 大提琴圆号（晶石洞战斗无缝循环 `38.94s → 94.31s`） |
| `res://assets/audio/music/bgm_boss.wav` | `c5e40cba-f90b-4887-9774-af0ed3638960` | 144 BPM 急促断奏弦乐群 + 交响战鼓 + 低音铜管（夜魇首领战无缝循环 `35.88s → 94.65s`） |
| `res://assets/audio/music/{flowers_at_dawn,sanctuary_theme,abyss_battle_theme}.wav` | `1abf2576` / `71429a3e` / `c5e40cba` 循环段母带 | 黎明花海终章曲、营地备用曲与深渊暗潮战斗曲（44.1kHz 双声道无损 PCM 循环） |
| `res://assets/audio/sfx/{ui_hover,ui_click,card_reroll,hit,player_hurt}.wav` | `5ed85edf-2fdb-4166-b5b1-b1322f0729b5` (`stinger_wood_1`) | 干声录音棚胡桃木/竹筹/低频木鼓单音母带无损裁剪：悬停轻拂、按钮叩击、重抽洗牌、怪物受击、角色受创 |
| `res://assets/audio/sfx/{wpn_beacon_stake,shoot,shield_break}.wav` | `d3b88960-d959-4f5e-a305-efcb519866a6` (`stinger_wood_2`) | 干声原声木槌与木质拨弦单音母带无损裁剪：灯桩落定、温暖拨弦发射、护盾震碎 |
| `res://assets/audio/sfx/{card_select,level_up,awaken}.wav` | `ec6f51ef-5f71-4333-acf3-a440c1789a5e` / `6348abfe-b73f-4125-afa8-4be7e9287d13` (`stinger_harp_1/2`) | 干声音乐会竖琴与钢片琴单音/琶音母带无损裁剪：选卡确认、角色与建筑升级、五级超武觉醒 |
| `res://assets/audio/sfx/{pickup,wpn_firefly,wpn_beacon_loop,wpn_pulse,wpn_star,wpn_prism,wpn_dandelion}.wav` | `b3eb2576-8b75-4d32-80f0-da16d9725fe0` / `e7bece66-006a-4472-89c2-e531cb6a4cdf` (`stinger_crystal_1/2`) | 干声琉璃钟琴与水晶风铃单音母带无损裁剪：点亮地图路灯（注：经验微光拾取已完全静音）、萤弹、灯桩成圈、光脉、回旋星、光棱、星絮 |
| `res://assets/audio/sfx/{boss_alert,flare}.wav` | `9c406a21-5672-4479-bd80-d8f70329bd9b` / `3e0a8938-ebce-4230-8671-cdcaaa4edf9b` (`stinger_horn_1/2`) | 干声交响圆号与低音提琴共鸣母带无损裁剪：夜魇降临预警号角、主动灯术/大招爆燃共鸣 |

### 2026-11-19 战斗战曲与肉鸽技能音效重制（解决音乐切片 SFX 跑调打架与战曲中频拥挤）

- `res://assets/audio/music/bgm_meadow.wav`：PixelLab MCP `create_music` (`51590ec6-de78-41c2-a4bb-ae641534b3e9`) + `make_music_loop` (`4509848b-d1bb-4dd6-9b93-92b5c5ec9081`) 生成，126 BPM D 小调暗夜奇幻律动（合成大提琴低音脉冲 + 轻刷鼓 + 稀疏木笛/钢片琴，无缝循环 `41.64s → 127.43s`），母带归档于 `assets/_source/pixellab/audio_2026_11_19/bgm_meadow_v2_loop.mp3`。
- `res://assets/audio/music/bgm_boss.wav`：PixelLab MCP `create_music` (`4eca1197-3c70-45d1-b202-7f9bb907d3ab`) + `make_music_loop` (`c74b96ee-3477-4ac8-9664-d845e5303c30`) 生成，144 BPM D 小调夜魇首领战曲（战鼓 + 低音大提琴切分 + 圆号/独奏小提琴，无缝循环 `44.57s → 129.35s`），母带归档于 `assets/_source/pixellab/audio_2026_11_19/bgm_boss_v2_loop.mp3`。
- `res://assets/audio/sfx/{wpn_firefly,hit,wpn_pulse,wpn_star,wpn_prism,wpn_dandelion,wpn_beacon_stake,wpn_beacon_loop,flare,awaken,player_hurt,shield_break,boss_alert,shoot,pickup,card_select,level_up}.wav`：由仓库自研脚本 `tools/audio/craft_roguelike_sfx.py`（扫频 Biquad 滤波噪声、低频下坠打击体、Karplus-Strong 物理拨弦与 D 小调五声锁音）生成，版权归本项目自有；原有胡桃木 UI 交互音 `ui_hover`/`ui_click`/`card_reroll` 沿用 PixelLab 录音棚木质单音。

### 2026-11-20 敌我弹道阵营视觉重制（PixelLab Pro Flash 弹头精灵）

- `res://entities/projectiles/glimmer_shot/art/shadow_bolt.png`：PixelLab MCP `create_image_pro_flash`（job `d7b08c15-c8b7-4880-8b15-c6c00e870784` / asset `ed091cdd-07c1-5f65-9ced-615962b4f7e3`），64×64 透明底暗蚀影刺（敌方可切碎轻弹），发行时如实披露 AI 生成。
- `res://entities/projectiles/glimmer_shot/art/abyss_orb.png`：PixelLab MCP `create_image_pro_flash`（job `bc694fa4-4168-4293-a601-112ee66ca89f` / asset `717f9a60-8a2a-5f31-a2a2-6fab215a53ee`），64×64 透明底漆黑吞光核猩红尖刺重弹（敌方不可切碎重弹），发行时如实披露 AI 生成。
- `res://entities/projectiles/glimmer_shot/art/star_lance.png`：PixelLab MCP `create_image_pro_flash`（job `762542be-a921-449f-af38-506844d8b446` / asset `f06c24b0-70d1-5c01-a304-f4e212e8bf51`），64×64 透明底暖月白香槟金星矢（友方观星贯矢弹头），发行时如实披露 AI 生成。
- `res://assets/vfx/telegraph_sigil.png`：PixelLab MCP `create_image_pro_flash`（job `a21af306-d47b-44d5-8c90-35e228144944` / asset `828290d9-4d74-52f9-bbc0-cbf19a3470c5`），256×256 透明底手绘漆黑荆棘与绯红眼纹诅咒预警法阵贴图，发行时如实披露 AI 生成。
- `res://assets/vfx/dark_hazard_pool.png`：PixelLab MCP `create_image_pro_flash`（job `20fad4d3-9b41-491d-bd77-f1d6a4776dd8` / asset `ad5e3349-0f49-53fb-ba7f-581a73e8eef1`），192×192 透明底非对称漆黑触手血纹瘴气池贴图，发行时如实披露 AI 生成。

