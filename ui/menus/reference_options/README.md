# 已批准横版设置页

当前参考为 `docs/production/reference/settings_close_only_revision.png`。
用户定向修订已删除底部重复返回，仅保留右上 X。

- 入口 `reference_options.tscn`，独立 F6 读真实 Settings 默认值。
- `fill(data)` 静默填入四滑杆/三开关，`focus_default()` 聚焦总音量。
- `command_requested(action: String, value: String)` 输出 normalized滑杆字符串、开关1/0；
  `key_bindings`、`settings_back` 的value为空。视图不修改模型或存档。
- 嵌入时取消/来源/焦点由总控处理；仅独立运行消费ui_cancel。
- 共用关闭按钮：`ui/common/window_close/window_close.tscn`，48×48。
- 可复用行控件保留，初始化信号有ready守卫；正式文本与状态均为真实控件。

完整来源、参考哈希、验收限制和后续差异见
`docs/production/reference_options_implementation.md`。
**功能验证与视觉验收分开：当前严格视觉仍未通过。**

测试命令：`python -X utf8 .agents/skills/godot/scripts/test/run_tests.py .
--tests-dir ui/menus/reference_options/checks --timeout 60`。
引擎需GODOT_BIN和隔离TEMP/APPDATA；截图脚本为`checks/capture_options.gd`，
输出目录取环境变量LANTERN_OPTIONS_OUT。
