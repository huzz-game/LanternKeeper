# 结算横版视图交接

日期：2026-11-17。状态：功能及接入实现，视觉严格比较仍未通过，不能作为商业视觉终验完成。

## 接口

入口 `res://ui/run_end/reference_result/reference_result.tscn`，根 `Control`，
`process_mode = ALWAYS`。可独立打开与 F6，缺省展示空记录，绝不拿概念花海当本局结果。

- `fill(data: Dictionary)`：ready 前后均可调用，复制输入；模型原字段 `elapsed`，不是
  `elapsedseconds`。其它字段为 `victory/bloom_ratio/kills/reward/saved/can_revive/save_error/
  can_discard_unsaved/progress/cave/arts/wicks`，沿用 `result_data.gd`。
- `action_requested(action: String)`：`photo/retry/return/revive/discard_unsaved`。
  保存、结算、复活、奖励计算和场景导航都由控制器处理。
- `get_action_control(action: String) -> Button`：返回对应实际按钮；未知 action 返回 null。
- `focus_default()`：复活状态聚焦复活，其余聚焦再来一夜。
- `snapshot() -> Image`：导出与所见同一 SubViewport；缺少有效完整快照返回 null。
  调用方应在 fill 后至少经过一次渲染，再读图片。
- `set_photo_status(message: String)`：独立花海导出反馈，不改变进度保存状态。
- `get_result_data() -> Dictionary`：深复制当前数据。
- `detail_requested(data: Dictionary)`：八槽共用组件的真实物品/配方信息；本页也有滚动详情区。

结算没有 X。可见时消费 `ui_cancel`，不结算、不退出、不丢弃奖励；隐藏页不消费取消键。
保存失败和待复活严格分开。`discard_unsaved` 只有模型允许且未保存、不可复活时可用。
各状态主体与底部预留高度一致；保存错误、导出错误均使用固定尺寸可滚动文本区。
两行动按钮右对齐；三行动状态居中。导出反馈不替代奖励保存反馈。

## 真实数据、地图与图标

- `progress` 必须为 4096 个有限、范围 0–1 的 `PackedFloat32Array`。缺失、长度错误、非有限值
  都禁止导出并显示无记录。零花、满花、洞穴状态仍使用真实快照。
- 宽幅地图 `result_flower_map.tscn` 完整显示 2048×2048 数据区域，保持相同比例；两侧是同一
  引擎地形材质的未种植背景，不延伸花开状态。导出也包含这段背景。
- 专用地图使用局部 240 世界单位暖光，不沿用旧缩略图 1500 的全图暖光。
- `result_bloom_field.gd` 是只读总览绘制，按真实格子散列采样，避免 `% 7` 采样形成斜条纹；
  花朵标记稍放大以便总览辨认。未修改世界脚本、世界 shader 或真实进度。
- 八槽必须复用 `ui/common/equipment_slot/equipment_slot.tscn`。本页只有视觉 StyleBox 与
  1.25 倍图标显示覆盖，灯芯框使用全槽高度；物品纹理仍是 `NightIcons.texture_for(id)`
  返回的原对象。`firefly` 与 `bottle` 不替换，灯术五点，灯芯数字徽章，觉醒只加徽章。

## 素材来源

`art/result_parts.png` 是 built-in image_gen 从批准的三种横版稿拆出的生产部件图集：
空白金边面板、无字标题饰条、空白金/木/红按钮与四个功能图标。实际文字、数字、按钮命中、
焦点、地图和装备都是独立 Godot 控件，没有完整效果图铺底。

原始参考路径、SHA-256、生成来源路径、提示词与 RGBA 检查见 `art/manifest.json`。
PNG 的透明区 RGB 仍有棕色，但 alpha 为 0；不得丢掉 alpha。此处为 AI 生成内容，未引入
第三方购买/下载素材；请总控将本清单合并进共享授权登记，当前工作线未修改该共享文件。
背景继续复用既有 `ui/menus/reference_prepare/art/background.png`，字体沿用 Noto Sans SC。

## 验证与证据

执行器 `verify.py` 为每次引擎运行隔离 APPDATA/TEMP/TMP/XDG_DATA_HOME，显式指定 Godot
4.7.2，外层 timeout 120 秒，各子检查也有超时。渲染使用 Compatibility + ANGLE 和 Dummy
音频设备，收尾 await 已有 `AudioManager.shutdown()`。

证据在 `build/result_landscape/`：

- `tests.log`：7 专项、86 断言；状态、完整/错误快照、满/空八槽、五级/觉醒/灯芯、数据不变异、
  鼠标悬停、方向键、手柄 D-pad、Esc/B 不隐式结算、长错误主体不位移。
- `validate.log`：全项目加载实例化，0 error / 0 warning；`run.log`：独立场景运行0诊断。
- `smoke.log`：本工作线两个场景各 2 秒输入与鼠标模糊测试，2/2，0 error/warning/finding。
- `layout_1280.json` / `layout_1920.json`：75 可见控件，0 overlap/offscreen/zero_size。
  1920 为实际输出分辨率，逻辑 UI 仍按 1280×720 的 canvas_items 伸缩。
- `capture_manifest.json`：实际引擎 framebuffer、分辨率、seed、状态与坐标。
  无前缀图片来自 seed42 的短时真实静止运行，其胜利/复活/保存标志仍是受控注入，非自然通关。
- `controlled_full_*`：总控明确授权的对齐夹具。3400 格由实际 `BloomField.illuminate()`
  点亮，显示83%；统计 08:32/412/86 和 4+4 装备为示例输入，**不是自然游玩证据**。
- 两组均拍 1280×720、1920×1080、1672×941；后者与原图同尺寸比较，无缩放、配准、调色
  或遮罩。`capture_source_hashes.json` 记录捕获前后相关源码 SHA，判定是否被并行写入影响。
- `prior_*` 保留重拍前证据；`compare_*` 保留各轮原阈值差异图、叠加图、热图、分区指标。

最终采信冻结证据，而非并行写入期间的 live 重拍：`verify_frozen.py freeze` 复用
`release_gate.make_snapshot`，1134 文件完整前后哈希一致。随后在相同冻结源中只改地图光圈
2400 / 240。`frozen_radius_2400/` 与 `frozen_radius_240/` 各18张截图，两轮捕获均0引擎错误、
0警告、源码stable；`lighting_ab.json` 确认两组唯一源码差异为这两个半径赋值。
小暖光使夜色恢复为蓝灰底，选用240；未改变进度、地形纹理或差异工具颜色。

`compare_frozen_240_*` 对三张1672×941原稿，覆盖率100%、无排除、默认阈值未改：

| 状态 | MAE（0–255） | SSIM | 门禁 |
|---|---:|---:|---|
| 胜利 | 39.0308 | 0.36599 | 未通过 |
| 保存失败 | 38.6462 | 0.35581 | 未通过 |
| 待复活 | 38.5278 | 0.35684 | 未通过 |

数值不是完成百分比。冻结源另跑7专项/86断言和全项目validate均通过。

## 仍未通过的视觉项

原图的蓝紫植被、花型密度和有机花路，与当前真实引擎地图的地形/进度形状仍有区别；不能用
伪造的参考花海替换。标题字体、叶枝、框角与槽边的精确曲率/发光、外部背景也还未逐项一致。
参考中普通状态 footer 的状态文字位置，与本页统一保存失败预留高度的排布也有差异。
严格图像门禁保持 **未通过**。这些差异不以功能测试、构建或导出成功抵消。

## 工具链注意

本机 dispatcher `scene_batch` 保存含共享槽的宿主时会把实例内部信号重复写入宿主，并覆盖
ViewportTexture 的本地化实例。已仅在本页清理这些重复项，并重新 `inspect_scene` 核对13条
本页静态连接。后续不要对该页盲目执行批处理再假定退出码0等于无运行错误。
