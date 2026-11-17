# 素材来源与商用授权登记表（Asset Licenses）

> 依据 `AGENTS.md` 第 2 节与第 8 节，所有入库音频、美术与字体素材均在此登记来源、生成工具与商用授权信息。

## 1. 背景音乐（BGM）

| 工程内路径 | 原始母带存档（`.gdignore`） | 来源与生成模型 | 风格与参数 | 授权与披露说明 |
|---|---|---|---|---|
| `res://assets/audio/music/sanctuary_theme.wav` | `assets/_source/flowmusic/lantern_in_the_abyss_take1_90bpm.m4a` | Google Flow Music (`https://www.flowmusic.app`, Lyria 3.5) — 项目 `DemoGame` (`Lantern in the Abyss - Take 1`) | 90 BPM 哥特暗黑大提琴与模拟合成器低音，裁剪 16 小节（42.67s）等功率交叉淡化无缝循环 WAV（`LOOP_FORWARD`） | 账号自有项目生成；Steam 上架时在 AI 披露问卷勾选“预生成音频资产” |
| `res://assets/audio/music/abyss_battle_theme.wav` | `assets/_source/flowmusic/lantern_in_the_abyss_take2_115bpm.m4a` | Google Flow Music (`https://www.flowmusic.app`, Lyria 3.5) — 项目 `DemoGame` (`Lantern in the Abyss - Take 2`) | 115 BPM 高燃深渊工业合成器与低音提琴律动，裁剪 20 小节（41.74s）等功率交叉淡化无缝循环 WAV（`LOOP_FORWARD`） | 同上 |

## 2. 战斗与交互音效（SFX）

> 注：Flow Music 为纯音乐/歌曲生成工作台，不含短促音效（SFX）合成模块；以下 6 个局内音效由仓库内置的 `make_sfx.py` 多层 DSP 合成器（含振荡器、噪声层、Sub-Bass 低频正弦层、低通滤波器扫频与 `-1.0 dBFS` 峰值归一化）程序化生成，100% 自有版权、可商用。

| 工程内路径 | 用途 | 合成预设与种子 | 时长与响度 |
|---|---|---|---|
| `res://assets/audio/sfx/shoot.wav` | 守夜光弹发射 | `preset=shoot, seed=11` | `0.13s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/hit.wav` | 命中/受击反馈（含 Sub-Bass 重击层） | `preset=hit, seed=23` | `0.13s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/pickup.wav` | 拾取火种/宝箱与 UI 确认 | `preset=coin, seed=37` | `0.41s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/level_up.wav` | 升级与超武合成四阶琶音 | `preset=powerup, seed=41` | `0.65s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/flare.wav` | 爆燃驱暗（Overdrive Flare）低频轰鸣 | `preset=explosion, seed=53` | `0.72s`, `-1.0 dBFS` |
| `res://assets/audio/sfx/boss_alert.wav` | 暮光巨像 Boss 降临警报 | `preset=alarm, seed=67` | `0.85s`, `-1.0 dBFS` |

## 3. 像素美术素材（PixelLab AI 生成）

- **生成平台与接口**：[PixelLab](https://www.pixellab.ai/)（通过官方 MCP 接口 `https://api.pixellab.ai/mcp` 生成）
- **生成工具脚本**：`tools/pixellab_mcp.py`（读取本地未入库的 `.pixellab` 密钥调用 `create_image_pixen` / `get_image`）
- **订阅与授权类型**：PixelLab 付费订阅（Tier 2: Pixel Artisan）— 官方条款授予生成资产的完整商业使用权（含 Steam 买断制发行与海外 Android/iOS 商业化发行）。
- **Steam AI 披露说明（Steamworks Content Survey）**：
  - 类型：**Pre-Generated（预生成静态像素资产）**，游戏运行时不包含任何实时生成式 AI 调用。
  - 范围：角色精灵、敌人与首领精灵、弹体与环刃武器贴图、火种与圣物宝箱拾取物贴图、关卡地面砖块与墓碑/黑曜石方尖碑装饰物贴图。

| 路径 (`res://`) | 尺寸 | 用途说明 | 生成模型 |
|---|---|---|---|
| `entities/player/keeper_sprite.png` | 32×32 | 提灯守夜人 · 亚伦（`keeper`）角色精灵 | PixelLab Pixen |
| `entities/player/pyromancer_sprite.png` | 32×32 | 余烬修士 · 赫斯（`pyromancer`）角色精灵 | PixelLab Pixen |
| `entities/player/templar_sprite.png` | 32×32 | 圣所卫士 · 薇拉（`templar`）角色精灵 | PixelLab Pixen |
| `entities/enemies/slime/slime_sprite.png` | 32×32 | 幽暗史莱姆（`slime`）敌人精灵 | PixelLab Pixen |
| `entities/enemies/shadow_bat/shadow_bat_sprite.png` | 32×32 | 影翼蝙蝠（`shadow_bat`）敌人精灵 | PixelLab Pixen |
| `entities/enemies/gloom_wisp/gloom_wisp_sprite.png` | 32×32 | 蚀光幽火（`gloom_wisp`）敌人精灵 | PixelLab Pixen |
| `entities/enemies/dusk_colossus/dusk_colossus_sprite.png` | 48×48 | 永夜巨像（`dusk_colossus` Boss）首领精灵 | PixelLab Pixen |
| `entities/projectiles/lantern_bolt/lantern_bolt_sprite.png` | 20×20 | 提灯光弹（`lantern_bolt`）飞行弹体贴图 | PixelLab Pixen |
| `weapons/cinder_orbit/cinder_blade_sprite.png` | 24×24 | 余烬环刃（`cinder_orbit`）环绕飞刃贴图 | PixelLab Pixen |
| `entities/pickups/ember/ember_sprite.png` | 20×20 | 火种/经验结晶（`ember`）拾取物贴图 | PixelLab Pixen |
| `entities/pickups/chest/relic_chest_sprite.png` | 32×32 | 圣物宝箱（`relic_chest`）Boss 掉落贴图 | PixelLab Pixen |
| `stages/graveyard/graveyard_ground_tile.png` | 64×64 | 静默墓园（`graveyard`）无缝石板地面贴图 | PixelLab Pixen |
| `stages/graveyard/tombstone_prop.png` | 48×48 | 静默墓园（`graveyard`）古旧墓碑场景装饰贴图 | PixelLab Pixen |
| `stages/abyssal_ruins/abyssal_ground_tile.png` | 64×64 | 深渊回廊（`abyssal_ruins`）黑曜石遗迹地面贴图 | PixelLab Pixen |
| `stages/abyssal_ruins/obsidian_pillar_prop.png` | 48×48 | 深渊回廊（`abyssal_ruins`）符文方尖碑装饰贴图 | PixelLab Pixen |
