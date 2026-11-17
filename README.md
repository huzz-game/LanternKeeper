# 灯守 · Lantern Keeper

> **一只小灯灵在夜里守护浮空的萤乡——光走过的地方会开出发光的花，花开成片，黎明就会提前到来。**

基于 **Godot 4.7（GDScript，`gl_compatibility`）** 研发的温暖治愈风 2D 类幸存者 Roguelite 游戏，面向 **Steam（PC 买断）** 与 **iOS / Android 海外移动端**。

## 当前开发版本：v0.5.0（Windows 优先）

主入口已切换为 `game/night/lantern_keeper.tscn`。新版实现了出征、战斗、升级、
首领、黎明结算、永久养成、解锁和再次出征的完整循环；旧版暗黑场景保留用于回归。
工作区正在整合原稿 UI 与新版 PixelLab 动画；视觉严格验收尚未通过，尚未通过 Steam 上架审核。

- 当前源码：用 Godot 4.7.2 打开 `project.godot`，按 F6 可测试独立场景，F5 运行完整游戏。
- `build/windows/` 与旧 `build/LanternKeeper-v0.5.0-windows.zip` 是历史产物，不能代表当前改动。
- 新发行检查产物位于 `build/release_reports/<时间>/`；仅使用对应 `release.json` 中
  `ok=true` 的源码包和 Windows 包。`visual_approval=pending` 表示仍未通过视觉终验。
- 操作：WASD / 方向键移动，Space / E 主动技能，Q 大招，Esc 暂停；支持首个手柄的左摇杆、
  十字键、X / Y / Start。菜单用鼠标或方向键 / Enter，手柄 A 确认、B 逐层返回。
- 设置 → 键盘设置可重绑移动、灯术、大招与暂停，支持冲突提示和恢复默认；首夜引导可关闭。
- 提着灯移动开花；沿仍然亮着的光迹绕回去触发圈光；灯术自动攻击。
- 永久进度保存在 `%APPDATA%/Godot/app_userdata/Lantern Keeper/lantern_profile.json`，
  设置在同目录 `settings.cfg`。v3 存档记录两张地图各自的花海纪录，兼容 v2 旧档；
  每局战斗不续存，退出后重新出征。不要删除存档目录来更新游戏。
- [版本范围、验证记录和后续发行工作](docs/v0_5_delivery.md)。

Windows 源码运行和构建（PowerShell）：

```powershell
$env:GODOT_BIN = 'D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
$env:PYTHONUTF8 = '1'
python tools/night_tools.py import
& $env:GODOT_BIN --path .
# 需要同版本官方 Windows export templates；执行检查、导出、独立启动和 ZIP 打包。
python tools/release_gate.py
```

---

## 核心特色

- **光是唯一核心属性**：**灯火**决定**光域**（攻击范围 = 自动拾取范围 = 开花范围），**亮度**决定伤害与开花速度。
- **花开即领地 & 圈光净化**：灯光扫过的草地会绽放发光花海（提供灯火回复、使影团显形减速并产出萤火）；移动留下的光迹首尾相接即可触发**圈光**，瞬间点亮圈内花海并净化所有影团。
- **让黎明提前到来**：全图开花率越高，黎明进度越快推进。

---

## 文档导航

- **[游戏设计文档总入口（GDD v2）](docs/gdd/README.md)** — 核心属性闭环、花开与圈光机制、角色三技能、构筑与觉醒、UI 视觉规范、PNG 程序化动效库
- **[项目工程与 AI 协作规范](AGENTS.md)** — Scene-First（`.tscn` 唯一结构真相）、Godot 4.7 强静态类型规范、对象池与 6 步验证门禁
- **[架构说明](docs/architecture.md)** | **[素材来源与授权登记](docs/asset_licenses.md)** | **[发行检查清单](docs/release_checklist.md)**
- **[当前交付控制台](docs/production/control_board.md)** | **[视觉验收方法](docs/production/visual_acceptance.md)**

---

## 本地运行与测试

```bash
export GODOT_BIN="/Users/huzz/Software/Godot_mono.app/Contents/MacOS/Godot"

# 启动游戏
"$GODOT_BIN" --path .

# 运行静态检查 + 全场景无头校验 + 单元测试
./tools/build_exports.sh
```
