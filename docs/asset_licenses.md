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
