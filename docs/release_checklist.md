# 《守夜灯火 / Lantern Keeper》商用上架与渠道发行清单

## 1. 渠道包体与变现隔离（已在 `export_presets.cfg` 与 `PlatformServices` 落地）

| 预设名称 | 目标平台 / 渠道 | Feature Tags | 商业化行为 |
|---|---|---|---|
| `Windows Desktop (Steam)` | Steam PC (Windows) | `steam,pc` | 买断制，无广告；局末“满灯油复活 / 双倍火种”作为游戏内免费【圣所赐福】直接触发；接入 Steam 成就 |
| `macOS (Steam)` | Steam PC (macOS) | `steam,pc` | 同上 |
| `Android (Overseas Ad+IAP)` | Google Play / 海外安卓 | `mobile,overseas` | 免费下载；局末复活与双倍火种走激励视频回调；购买 `remove_ads` 内购后永久免广告直接领奖 |
| `Android (TapTap CN Playtest)` | 国内 TapTap 篝火测试 | `mobile,taptap_cn` | 无版号合规模式：`PlatformServices.is_taptap_cn_playtest()` 自动关闭一切激励广告与内购入口 |

## 2. 上架前必检项（Release Gate）

- [x] **无障碍与光敏保护（WCAG 2.3.1）**：设置菜单提供 `减弱强光闪烁 (光敏无障碍保护)` 与 `震屏强度 0%~100%` 调节。
- [x] **生命周期自动存档**：移动端切后台（`NOTIFICATION_APPLICATION_PAUSED`）与 PC 关闭窗口（`NOTIFICATION_WM_CLOSE_REQUEST`）均触发 `SaveService` 原子写入与备份。
- [x] **低端机渲染兼容**：统一采用 `gl_compatibility` 渲染器与 `CPUParticles2D` 对象池，避免移动端首次释放技能时的管线编译卡顿。
- [ ] **Steam 商店配置**：上传 Capsule 图、配置 Steam Cloud 路径（`user://save_meta.json`）、在 AI 内容披露问卷中如实说明程序化音频与辅助代码生成。
- [ ] **Android 签名**：使用正式 `.keystore` 通过环境变量注入签名，不将密钥提交进仓库。
