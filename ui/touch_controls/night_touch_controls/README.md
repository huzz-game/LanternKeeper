# 新版触屏输入适配

`night_touch_controls.tscn` 继承已有 `virtual_joystick.tscn`，保留其静态外观，
将方向转换为独立虚拟设备上的 `move_left/right/up/down` InputMap 事件。
主角继续使用 `Input.get_vector()`，不需要另一个移动分支。

## 静态接入

在 HUD 的全屏 Control 下静态实例化 `night_touch_controls.tscn`。
在场景实例上设置 `gameplay_enabled = false`；出征时由应用控制器调用
`set_gameplay_enabled(true)`，菜单/结算时调用 `set_gameplay_enabled(false)`。
若左下有武器槽，可覆盖 `offset_top = -360.0`、`offset_bottom = -200.0`。

把 `touch_actions.tscn` 静态实例化到 HUD 的 1280×720 逻辑坐标
`ReferenceLayout` 下。根为 Node2D，默认隐藏，只含透明的原生 TouchScreenButton：

| 节点 | 动作 | 中心 | 半径 |
| --- | --- | --- | --- |
| Flare | flare | (1110, 620) | 75 |
| Ultimate | ultimate | (1230, 625) | 43 |

由应用同步热区根的 `visible` 与摇杆有效显示状态；暂停、失焦、菜单和结算时隐藏。
热区沿用现有 HUD 按钮美术，不能另放一个全屏拦截 Control 覆盖它。
热区隐藏会由 TouchScreenButton 释放仍按下的动作。应用只需保留原有技能动作处理。

## 接口与输入归属

- `force_show`：桌面调试显示；同时兼容 `Settings.always_show_touch_controls`。
- `gameplay_enabled` / `set_gameplay_enabled(bool)`：应用控制是否可用。
- `cancel_touch()`：立即复位当前指针并清空自身虚拟轴。
- `touch_direction() -> Vector2`：当前归一化方向，仅供显示或诊断。

移动端自动显示；F6 单独运行摇杆也自动显示。仅捕获从固定左侧区域开始的一个指针，
按指针索引追踪；其他手指继续分发给技能按钮。拖动可离开区域，方向仍限制在单位圆；
抬起或取消必须重新按下才能继续移动。忽略触摸派生的模拟鼠标事件。
暂停、应用失焦/挂起、控制器禁用、父级隐藏、销毁都会清除自身注入的方向。

物理键盘、手柄与触摸分别保留其来源状态。没有对移动动作调用 `action_release()`。
Godot 删除 InputMap 事件会清空同动作的其他按下态，因此注册的中性虚拟设备槽在
进程内保留并复用，场景退出仅清零该槽；反复进入不会逐局增加映射。

## 验证

```powershell
$env:GODOT_BIN = "D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
python .agents/skills/godot/scripts/test/run_tests.py . --tests-dir ui/touch_controls/night_touch_controls/tests --select night_touch_controls --timeout 60
```

7 项合成测试覆盖键盘/手柄共存、第二指针隔离、实际技能热区多点输入、暂停/失焦/禁用、
取消与越界拖动、销毁清理、设备槽复用、创建时保留物理按键。测试经 Viewport.push_input
分发触摸事件，使用独立 APPDATA；fixture 使用真实适配和热区场景，未直接调用输入处理器。
独立 F6 和限定目录 validate 无错误/警告，场景结构由 inspect_scene 核对。
摇杆 inspect 的工具进程曾报告 utils.gd / SeededRng 脚本退出引用，原日志保留在
`build/reports/night_touch_probe/inspect_verbose.log`；运行与测试没有该诊断。

尚未在 Android/iOS 真机测试。主场景的实际缩放、HUD 热区位置、刘海/安全区域、
系统触摸取消与后台恢复，需在设备上验收；本组件不包含广告、内购或签名流程。
