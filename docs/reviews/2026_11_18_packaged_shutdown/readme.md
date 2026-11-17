# 实际 Windows 导出包关闭诊断

引擎：官方 Godot 4.7.2。这里是诊断证据，不是商业或视觉验收。

源工程能通过导入、校验、测试和主场景启动，编译后的真实 EXE 却在 headless
退出时保留 SeededRng 脚本（3 ObjectDB、1 resource）。完整项目的隔离对照如下：

| 版本 | 变化 | 实际 EXE 退出 |
|---|---|---|
| baseline | 原代码 | 残留 |
| preload | GameState 提前 preload 随机工具 | 残留 |
| factory | 内部用 get_script().new，保留自身类型签名与局部变量 | 残留 |
| decoupled | derive 返回及局部变量改为 RefCounted，外部调用方明确转换 | 0诊断 |

每项 import/export/binary 原始日志及涉及脚本原文均保留。未修改随机算法、盐值、
种子或权重；新增回归核对原版 EXE 已记录的十个派生随机值，以及子流不推进父流。
最小独立随机工具示例未复现完整项目的泄漏，不能把本结论扩展为所有自身类型必然泄漏。

后续完整门禁的根级88项测试、七组部件测试、89场景冒烟、校验、导出与解压后headless
启动已通过，见 release_before_normal_close.json。渲染模式用 --quit-after 强制结束时，
仍遗留正在播放的 WAV 和 playback；该失败保留于 forced_rendered_exit.log。

冒烟报告有两条info记录：预制子弹在生命周期结束时释放自己、输入模糊测试触发了
主菜单退出按钮。没有错误或警告；不把提前结束的剩余帧称为已经执行。

玩家正常关闭窗口会走应用已有的停止战斗、保存和 await AudioManager.shutdown 流程。
normal_window_close_v2 是同一个真实ZIP解压后的EXE，由独立工作目录启动，使用项目的
默认ANGLE设置（未传渲染器覆盖）、Dummy音频，并向该进程的可见窗口发送一次WM_CLOSE。
主场景加载和图形设备日志均核实，正常退出0错误0警告。它验证真实图形启动及关闭路径，
不验证实际音频设备、帧率或画面一致性。

第一轮 normal_window_close 等待实时文件日志的“主场景完成”行，但release日志缓冲尚未
刷新，导致60秒超时；原失败保留。修正的工具等待本进程可见窗口稳定，再发普通关闭请求，
退出后从完整日志核对主场景和图形设备；无诊断豁免，无WM_QUIT强杀伪装正常退出。
引擎 --quit-after 绕过正常应用关闭仍有音频退出残留，不将其标为已修复。

原始证据校验见 evidence_manifest.json；局部 .gitattributes 防止Git换行变换原始日志。
独立同帧捕获、完整游玩、最终发布ZIP仍各有自己的冻结版本和门禁。
