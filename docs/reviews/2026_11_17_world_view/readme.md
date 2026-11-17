# 世界视角、碰撞和遮挡验证

本目录的 `world_gameplay.png`、`tree_behind/front.png`、`rock_behind/front.png`
均来自 Godot 4.7.2 实际主场景渲染，无后期合成、裁剪、缩放、调色。
场景按受控种子 1117、人工花区和 20 个敌人设置，以便复验，不代表自然游玩进度。

`capture_report.json` 保存运行命令、隔离存档路径、原始诊断和图片 SHA-256。
`capture_world_view.py` 使用临时 APPDATA，不读写用户的正常存档。
运行时没有 SCRIPT ERROR；退出保留原有 `SeededRng` 脚本引用信息，原始日志未过滤。

## 验证结果

- `verification_summary.json` 汇总 lint、validate、85 项全套测试、5 项障碍专项、
  79 个场景冒烟、NightWorld 300 帧运行。
- `inspections/` 用 dispatcher 检查所有新建物体、碰撞组件、物理夹具和修改场景的
  实际节点路径；Solid/Footprint、WorldMover/Footprint 均位于正确父节点下。
- `scene_operations.json` 和 `refinement_operations.json` 是实际使用的结构化场景操作。
- `import.log` 是早期共享 UI 连接仍在调整时的导入记录；其中重复信号报错随后由
  UI 所属任务修复。最终状态以 `validate.log`、`tests.log`、`capture.log` 为准。
- 全场景模糊输入有两项 info：旧投射物正常自结束、主菜单退出按钮被触发；
  没有场景报错或阻塞。

## 参考图对比边界

批准参考：`docs/production/reference/world_view_target.png`。
参考和实机均为 1672×941。`comparison/report.json` 保持默认严格阈值，
检查全画面及四个显式区域，无排除遮罩、无变换。
结果为 **mismatch**：MAE 23.9735、SSIM 0.4907；这些数值是图像差异，
不是还原完成百分比，也不能报告为像素一致。

已落地的是统一斜俯视地表、较矮花丛、宽顶面树石、连续石板路、较小角色比例、
贴地阴影及脚底深度排序。具体树石纹理、路径细节、花量和敌人分布仍不同于概念图。
本轮碰撞/遮挡的验收证据是物理测试和固定相机实机前后截图。

资产来源和新版世界物理层说明见 `docs/production/world_view_assets.md`。
