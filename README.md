# 灯守 · Lantern Keeper

> **一只小灯灵在夜里守护浮空的萤乡——光走过的地方会开出发光的花，花开成片，黎明就会提前到来。**

基于 **Godot 4.7（GDScript，`gl_compatibility`）** 研发的温暖治愈风 2D 类幸存者 Roguelite 游戏，面向 **Steam（PC 买断）** 与 **iOS / Android 海外移动端**。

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

---

## 本地运行与测试

```bash
export GODOT_BIN="/Users/huzz/Software/Godot_mono.app/Contents/MacOS/Godot"

# 启动游戏
"$GODOT_BIN" --path .

# 运行静态检查 + 全场景无头校验 + 单元测试
./tools/build_exports.sh
```
