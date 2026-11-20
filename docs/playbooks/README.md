# Skill 孵化手册（Playbooks）

本目录记录《守夜灯火 / Lantern Keeper》以初始角色 **阿萤** 为样板打磨核心玩法期间的全部**调整方法、实战问题、设计规律与验收红线**。
待阿萤核心循环（玩法 / 视听 / 数值 / 手感）完全调顺后，按本目录内容提炼为 `.agents/skills/` 下的项目专属 Skill，用于后续低成本扩张新角色、新卡牌、新怪物与新关卡。

## 目录索引

| 文件 | 对应未来 Skill | 当前状态 |
|---|---|---|
| [character.md](character.md) | `create-character`（创建/调优角色） | 初始化（以阿萤为样板） |
| [card.md](card.md) | `create-card`（创建/调优卡牌/升级） | 初始化 |
| [enemy.md](enemy.md) | `create-enemy`（创建/调优怪物） | 初始化 |
| [audio_vfx.md](audio_vfx.md) | `craft-audio-vfx`（肉鸽音频与特效制作） | 已完成现状体检与行业规律沉淀 |
| [issues_log.md](issues_log.md) | 避坑红线汇总 | 持续追加 |

## 统一记录格式

每次调整完一个具体问题，按以下 4 段追加记录，方便后续直接转写为 `SKILL.md`：

1. **现象 / 问题**：实机体验哪里不对，具体表现是什么。
2. **根因与改动**：改了哪些 `.tscn` / `.gd` / `.gdshader` / `.tres` / 素材及关键参数。
3. **提炼规律（红线）**：以后新增同类内容必须遵守的标准与禁止事项。
4. **验收标准**：怎么验证通过（视觉截图 / 听感试听 / 性能与 lint）。
