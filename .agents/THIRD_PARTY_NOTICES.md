# Third-Party Agent Skills — Notices

本目录 `.agents/skills/` 下的以下 skill 原样引入（未修改）自开源项目，仅供开发期 AI Agent 使用，**不随游戏发布**。
许可证全文见 `.agents/third_party/`。

| Skill 目录 | 来源仓库 | 许可证 | 版权 |
|---|---|---|---|
| `godot/` | https://github.com/haxqer/godot-skill （`skill/godot/`） | MIT | © 2026 Qian Xiao |
| `scene-organization/` `gdscript-patterns/` `godot-optimization/` `resource-pattern/` `component-system/` `ability-system/` `event-bus/` `godot-code-review/` `godot-testing/` `mobile-development/` `input-handling/` `responsive-ui/` `hud-system/` `export-pipeline/` `tween-animation/` `particles-vfx/` `state-machine/` `godot-debugging/` `camera-system/` `audio-system/` `2d-essentials/` | https://github.com/jame581/GodotPrompter （`skills/`） | MIT | © 2026 GodotPrompter Contributors |
| `game-feel/` `save-systems/` `performance-optimization/` `steam-publish/` `roguelike/` `godot-nodes-scenes/` | https://github.com/gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0（见 NOTICE） | gamedev-skills |

`docs/templates/` 下的文档模板来自 https://github.com/Donchitos/Claude-Code-Game-Studios（MIT，© 2026 Donchitos）。

## 项目覆盖规则
上述 skill 与仓库根目录 `AGENTS.md` 冲突时，以 `AGENTS.md` 为准。已知冲突：
- 多个 skill 示例在 `_ready()` 中用代码连接**静态子节点**信号 → 本项目改为 `.tscn` 的 `[connection]`。
- `godot` skill 的 `scaffold_project.py` 预设目录结构 → 本项目使用 `AGENTS.md` 第 2 节目录结构。
- `godot` skill 默认像素风、默认 `imagegen` 生成美术 → 本项目美术以购买素材包为主。

## 调研过但未引入
- htdt/godogen（MIT）：其"构建期用脚本生成场景"的核心模式与本项目场景优先规则冲突，仅借鉴了 `timeout` / `SCRIPT ERROR` 检查思路。
- thedivergentai/Game-Dev-Agentic-Skills（LGPL-3.0）：仅参考设计思路，不复制代码。
- Maaack/Godot-Game-Template（MIT，但维护者明确拒绝 AI Agent 使用）：不使用。
- BlueBirdBack/godot-cursorrules：内容较泛，且要求"不直接输出场景源码"与本项目冲突。
