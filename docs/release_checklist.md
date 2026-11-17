# 《守夜灯火 / Lantern Keeper》发行检查

更新：2026-11-18。预设、代码实现、真实平台验收分别记录；预设名称不表示已经接入商店服务。

## 渠道状态

| 预设 | Feature Tags | 当前实现与缺口 |
|---|---|---|
| Windows Desktop (Steam) | steam,pc | 可导出独立Windows程序；当前新版主流程提供一次免费复活。尚未接入并验收Steam SDK、AppID、成就和Cloud。 |
| macOS (Steam) | steam,pc | 预设存在；本机未完成macOS构建、签名、公证和运行验收。 |
| Android (Overseas Ad+IAP) | mobile,overseas | 预设与平台封装存在；广告SDK、完成回调、IAP收据验证未实现，未通过移动商业发行验收。 |
| Android (TapTap CN Playtest) | mobile,taptap_cn | 测试渠道标记及平台层广告/IAP禁用分支存在；仍需实际测试包和入口验收。 |
| iOS | — | 尚无导出预设和签名/真机验收。 |

`PlatformServices.is_steam_available()` 当前也接受feature tag，因此不能作为真实SDK初始化成功的证据。
广告/IAP占位实现不会伪造购买成功；新版主流程的复活直接进入游戏逻辑，尚未接入移动广告回调。
旧文档所述“双倍火种”等旧流程不能当作新版已交付功能。

## 已有技术证据

- [x] 设置含减弱闪烁和震屏强度控制；功能存在不代表已完成WCAG光敏闪烁测量或认证。
- [x] 当前永久进度由 `NightProfile` 保存至 `user://lantern_profile.json`；事务、备份、未来版本保护与失败重试有自动测试。
- [x] PC窗口关闭进入保存及音频异步清理；实际解压EXE的正常WM_CLOSE路径已单独验证。完整冻结发行门禁仍须逐版本通过。
- [x] 项目使用 `gl_compatibility`，Windows默认ANGLE已在本机Intel UHD630验证启动；这不是低端手机或压力60FPS达标证据。
- [x] 触屏移动/技能多触点模拟与暂停清理有自动测试；实体触屏设备尚未验收。

## 本地项目交付验收

- [ ] 最终统一冻结源码：lint/validate无错误与警告，规则与部件测试、场景冒烟、真实主流程通过；以最新 `release.json` 和包哈希为准。
- [ ] 严格视觉比较通过，含原稿UI、新版演员及用户批准的世界参考；不得把布局检查通过等同于画面还原通过。
- [ ] 最终版本目标硬件压力性能与真实音频设备验证；当前渲染性能优化仍在测量。
- [ ] Windows源码包与独立程序包完整交付，脱离项目目录解压启动及正常退出通过。
- [ ] 双地图十层自然推进、跨局购买/解锁/重启和新玩家教学验收。

最新本地技术检查点已通过103项根测试、95场景及解压EXE启动/正常关闭，
见 `docs/reviews/2026_11_18_hud_recipe_checkpoint/`（冻结 `cca4dee`，03:38）。
这套完整包尚不含后来的 `cf90342` 结算布局修正。原始发行包六轮性能记录见
`docs/reviews/2026_11_18_release_formal_performance/`：180活跃敌人压力场景的
P95均值26.7123ms，未达到稳定60FPS；GPU计时无效，真实音频硬件未验证。
后续一次未修改03:38发行包的WASAPI启动检查返回ERR_CANT_OPEN并回退Dummy，严格门禁失败；
音频服务处于Running，但PresentOnly AudioEndpoint查询无匹配。未改系统音频设置或重试，
原因尚未确定，见 `docs/reviews/2026_11_18_wasapi_startup_failure/`。正常关闭和正式存档
未变不等于音频播放通过，仍须在可用输出端点环境完成验证。
它仍缺视觉与压力性能终验；
后续源码改动必须重新冻结验证。Steam账号配置和移动SDK不作为本地Godot项目
能否运行的判断条件，以下仅适用于相应渠道正式发布。

## 对应渠道正式发布验收

- [ ] Steam真实SDK/AppID、成就调用、Cloud冲突与跨设备同步、depot及商店审核完成。
- [ ] Steam Cloud按当前 `user://lantern_profile.json` 的实际操作系统用户目录映射配置；旧 `save_meta.json` 路径不可沿用。设置文件另为 `user://settings.cfg`，是否同步须单独决定。
- [ ] 商店素材、语言支持和AI内容披露与实际产物一致；披露预生成AI美术/动画等真实用途，素材来源见 `docs/asset_licenses.md`，不能只披露辅助代码。
- [ ] 对应平台正式签名、安装升级、后台生命周期、实体手柄/触屏和平台服务回调完成实测；签名密钥不得进入源码包。

证据入口：`docs/production/control_board.md`、`docs/production/night_depth_handoff.md`、
`docs/reviews/2026_11_18_packaged_shutdown/`、`docs/reviews/2026_11_18_local_pursuit_fix/`。
