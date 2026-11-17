# 实际系统音频启动：未通过

本次只启动一次已验证SHA的03:38发行ZIP（cca4dee），解压到独立目录，显式请求WASAPI，
隔离APPDATA/LOCALAPPDATA/TEMP。没有修改包或生产文件，正式存档与设置前后哈希相同。
进程45秒上限；对本进程可见窗口发送普通WM_CLOSE，正常退出。图形设备和主场景载入
出现在日志，但严格verifier因音频错误拒绝，不能把退出码0视为通过。

原始日志明确记录audio_device_init:275返回ERR_CANT_OPEN，随后WASAPI输出设备初始化
失败，最终回退Dummy。因此没有真实音频后端或听感通过结论；也没有混音、音量、设备
切换或音频硬件认证。本次未重试、未改Windows音频服务/设备/用户设置。

后续只读Windows库存记录显示Audiosrv和AudioEndpointBuilder均Running，Intel显示器
音频与Realtek设备状态OK/错误码0；PresentOnly AudioEndpoint查询未匹配任何对象。
这些结果支持继续调查当前端点环境，但不足以确定具体硬件/驱动原因，不能据此声称
游戏音频代码无缺陷。原运行summary中audio_evidence为null，是verifier先抛错导致该段
提取未执行；完整错误保存在原始wasapi_startup.log与engine.log，不修改历史summary。

这是已有发行检查点的后端启动检查，不是最新全部源码的发行验收。后续在可用音频
端点环境验证仍待完成。raw文件均保留原字节，file_hashes.json可校验。
