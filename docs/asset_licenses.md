# 素材来源与商用授权登记表（Asset Licenses）

> 依据 `AGENTS.md` 第 2 节与第 8 节，所有入库音频、美术与字体素材均在此登记来源、生成工具与商用授权信息。

## v0.5 新增登记（2026-11-17）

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

以下为既有资产登记，保留原记录。它们的账号授权描述来自既有项目文档，本轮未重新核验。

## 1. 背景音乐（BGM）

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
