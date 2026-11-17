# 图标化设置组件（整页布局待批准）

用户纠正要求使用横版单页。三联稿只用于美术语言与图标语义，不能作为窄竖向页面布局。
本目录当前只有独立行控件与图标，没有设置整页，也未接入主场景。

- `settings_slider_row.tscn`：暖金语义图标、短标签、实时百分比、0..1 滑杆。
- `settings_toggle_row.tscn`：语义图标、短标签、明确的开启/关闭文字与拨钮。
- 两者继承 `reference_dialog` Theme；所有布局、样式与信号均定义于场景。
- `action` 是静态实例参数；`fill(data: Dictionary)` 读取相同 action 的值且不发信号。
- `command_requested(action: String, value: String)` 仅表示用户意图；不读写 Settings、存档或窗口。
- `focus_default()` 聚焦该行输入控件。整页批准后应静态设置所有行和底部按钮的焦点链。

最终页面契约继续保留：master/music/effects/shake 为0..1数值，flash/fullscreen/guidance
为布尔值；输出滑杆值为归一化字符串、开关为"1"/"0"；key_bindings/settings_back 值为空字符串。
最终页面必须保留全部四滑杆、三开关、键位设置和返回，不把未组合的草稿当作交付页面。

图标是本项目原创 SVG 设置符号，不含游戏物品图标、不从生成图重绘物品。图标分别表达
总音量、音乐、音效、震屏、减弱闪光、显示、引导、键盘和返回；无需第三方素材授权。
未生成或修改批准稿，未改其它生产素材。等待用户批准一页一张16:9参考后再布局和整页验收。

验证记录：`build/reports/reference_options_rows/`。4项单测通过；限定目录validate为0错误0警告；
两个独立行控件分别在1280×720、1920×1080运行截图，offscreen/zero_size门禁通过；
inspect_scene分别核对6节点和4节点，静态连接均指向对应行脚本。
一次共享工程import有退出资源引用诊断，原日志保留；后续行控件运行、测试与validate无该诊断。
这些截图只证明行控件的显示与运行，不代表整页已设计、视觉目标已验收。
