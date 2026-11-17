# 世界视角、碰撞和遮挡验证

本目录的 `world_gameplay.png`、`tree_behind/front.png`、`rock_behind/front.png`
均来自 Godot 4.7.2 实际主场景渲染，无后期合成、裁剪、缩放、调色。
场景按受控种子 1117、1311/4096 实际花格（32%）、19 个敌人落点、四灯点亮设置，
关闭教学，以便复验，不代表自然游玩进度。前后使用相同 Compatibility ANGLE 后端
与 Dummy audio；音频不属于此次视觉验收。

`capture_report.json` 保存运行命令、隔离存档路径、原始诊断和图片 SHA-256。
`capture_world_view.py` 使用临时 APPDATA，不读写用户的正常存档。
运行时没有 SCRIPT ERROR；退出保留原有 `SeededRng` 脚本引用信息，原始日志未过滤。

## 验证结果

- `verification_summary.json` 区分碰撞基线和视觉后续修正的检查：碰撞提交
  `9ad5ed2` 通过 lint、validate、85 项全套测试、5 项障碍专项、79 个场景冒烟、
  NightWorld 300 帧运行；外观修正另通过新增六个平石和场景的 7/7 冒烟及实机捕获。
- `validate_collision_baseline.log` 为碰撞提交的通过记录。外观修正时的全局检查
  `validation_shared_ui_in_progress.log` 遇到并行设置 UI 尚未导入的图片；该部分由
  总控整合后统一验收，不能把碰撞基线的通过记录说成最后全项目快照的通过记录。
- `inspections/` 用 dispatcher 检查所有新建物体、碰撞组件、物理夹具和修改场景的
  实际节点路径；Solid/Footprint、WorldMover/Footprint 均位于正确父节点下。
- `scene_operations.json` 和 `refinement_operations.json` 是实际使用的结构化场景操作。
- `import.log` 是早期共享 UI 连接仍在调整时的导入记录；其中重复信号报错随后由
  UI 所属任务修复。各阶段状态分别保留在上述门禁记录、`tests.log` 和 `capture.log`。
- 全场景模糊输入有两项 info：旧投射物正常自结束、主菜单退出按钮被触发；
  没有场景报错或阻塞。

## 参考图对比边界

批准参考：`docs/production/reference/world_view_target.png`。
参考和实机均为 1672×941。`comparison/report.json` 保持默认严格阈值，
检查全画面及四个显式区域，无排除遮罩、无变换。
结果为 **mismatch**：最新同状态 before 的 MAE 22.9189、SSIM 0.5060，
after 的 MAE 22.8416、SSIM 0.4976。指标并非一致改善；这些数值是图像差异，
不是还原完成百分比，也不能报告为像素一致。

已落地的是统一斜俯视地表、较矮花丛、宽顶面树石、连续石板路、较小角色比例、
贴地阴影及脚底深度排序。具体树石纹理、路径细节、花量和敌人分布仍不同于概念图。
本轮碰撞/遮挡的验收证据是物理测试和固定相机实机前后截图。

总控已通过碰撞与遮挡复核，尚未通过整体视觉还原。剩余差异为低矮地表草叶的
连续覆盖、花带边缘和光色；交总控组织视觉只读复核，不以新概念图替代批准原图。
同状态前后数据详见 `visual_refinement_summary.json`，旧外观来自独立临时源码副本，
没有在主工作区来回覆盖生产文件。

资产来源和新版世界物理层说明见 `docs/production/world_view_assets.md`。
