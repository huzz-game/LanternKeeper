# P0-A/B 低叶底层实验：未通过视觉验收，未保留在运行时

依据 `docs/production/world_view_readonly_audit.md`，仅实验地表低叶和开花区边缘过渡。
未改花朵48–70尺寸、4/5抽样、1311/4096花格、碰撞、地标、HUD和光色参数。

**总控拒收结论**：出现低叶的方向合理，但程序几何仍像分散的平涂三角/星状符号，
不是批准图中有笔触、阴影和层次的小叶簇；花簇仍显孤岛。因此不把P0标为通过。
`living_meadow.gdshader` 已逐字节恢复为本轮前的提交版本，运行时不包含本候选。

## 保存的证据

- `source_before.gdshader`：本轮前源码；`source_candidate.gdshader` 和 `candidate.patch`：
  已编译、实际捕获但被拒收的候选。SHA-256 与恢复状态见 `scope.json`。
- `world_gameplay.png`、树/石前后截图：候选实际 Godot 渲染；由
  `capture_report.json` 记录哈希和相同32%受控场景。没有后期改图。
- `first_pass/`：圆叶首稿及源码，因印章感明显而拒收，保留试验过程。
- `comparison/` 和 `baseline_comparison/`：1672×941原尺寸、100%覆盖、默认阈值、无变换。
  候选 MAE22.8684、SSIM0.4954；基线 MAE22.8416、SSIM0.4976，均为mismatch。
  指标并未改善，不能称为还原度提升或验收通过。
- `lint_runner.log`、`validate_runner.log`：候选 lint/validate 均0 error、0 warning；
  `capture_report.json` 实机捕获无诊断。这些只验证实现可运行，不能替代美术验收。

## 滚屏专项

`tools/check_ground_cover_scroll.gd` 使用实际NightWorld场景，暂时隐藏角色、地标和路灯，
冻结花簇摇摆，只隔离地表空间稳定性。原始图 `scroll_initial/panned/returned.png` 保留。
已知80世界单位相机平移、1.15缩放对应92像素；在明确的960×560矩形内比对，
平移后按已知运动关系检查的最大通道误差为0，回到原位误差亦为0。
这不是目标图配准，也不是参考图相似度评估。

`scroll.log` 保留退出时2个ObjectDB/1个资源引用提示；没有SCRIPT ERROR。
滚屏误差为0只说明世界坐标稳定，不代表退出清理或性能已经全部通过。

## 后续复核方向

已发总控统一转视觉peer只读复核。建议检查现有美术或为既定叶底生成透明、无花、
多变体小叶簇纹理，经shader/批量绘制保持批准图笔触。不要继续累加简单几何叶形。
P0-C局部光色、P1石路/岩石摆位、star装备与星迹夹具差异继续留档，未在本轮混改。
候选新增四次邻域mask读取；没有有效性能测量，不声称无性能成本。
