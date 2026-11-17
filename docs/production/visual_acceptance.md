# 实机与设计图一致性验收

用户于 2026-11-17 明确要求：实机颜色、布局、间距、边框、阴影等细节必须与生图参考一致。
本工具用于揭示差异，不能把“同一风格”转换为“一致”，也不能替代真实截图或人工验收。

## 使用方式

依赖只包含 Pillow 和 NumPy。普通完整 Python 环境中：

```powershell
python -m venv build/visual_venv
build/visual_venv/Scripts/python.exe -m pip install -r tools/visual_requirements.txt
build/visual_venv/Scripts/python.exe -m unittest discover -s tools/tests -p test_visual_compare.py -v
build/visual_venv/Scripts/python.exe tools/visual_compare.py reference.png actual.png --out build/visual/menu
```

本机 PATH 上的 `D:/software/Python314/python.exe` 为精简发行版，缺少 venv/pip。
本轮使用 Codex 随附完整 Python 3.12 在 `build/visual_venv` 创建隔离环境，没有修改系统 Python。

退出码 `0` 为全部阈值通过，`1` 为有效比较但存在超阈值差异，`2` 为输入或比较配置无效。
调用方必须检查本次退出码和报告中的输入 SHA256，不得将输出目录里上一次的成功报告用于本次失败。

尺寸必须相同。仅在参考与实机宽高比完全相同时，可以显式传 `--scale-reference`，将参考图以
Lanczos 等比缩放到实机尺寸；报告记录比例与滤镜。若有明确理由（如设计图相差一像素的宽高比），
可显式传 `--letterbox-reference`：按统一比例适配画布，尺寸四舍五入到像素，其余区域居中透明补边；
报告记录原尺寸、比例、补边和整数栅格取整，补边不会自动排除检查。两种参数互斥。
工具不自动裁切、移动配准、拉伸、调整色彩或
模糊，以免掩盖布局与风格偏差。EXIF 方向不为正向或 ICC 配置不同会拒绝比较，必须先明确处理来源。

## 固定捕获条件

每张批准的设计图应对应一个明确的游戏状态与单独的验收记录：场景路径、分辨率、视口缩放、
角色、关卡、种子、时间/帧号、敌人位置、升级选项、鼠标悬停/焦点、字体、资源版本、渲染器。
时间驱动 shader 和动画也要固定。截图来自 Godot `ViewportTexture.get_image()` 或实机帧缓冲，
不能用生图代替实机。无头 dummy 渲染器不能用于画面验收。

先批准设计参考，保留其原始字节及 SHA256。不得将当前游戏截图悄悄换成“设计基准”来制造通过。
参考变更必须由用户批准或已授权的具体设计决策支持，并保留旧参考与变更说明。

## 分区与动态排除

传入 `--config config.json` 可显式指定命名检查区域与动态排除矩形。所有坐标均为比较后实机像素，
格式是 `[x, y, width, height]`；超出图像、空区域、重复名称、无理由遮罩会拒绝执行。

```json
{
  "regions": [
    {"name": "health_frame", "rect": [32, 24, 280, 56]},
    {"name": "skill_panel", "rect": [940, 580, 300, 110]}
  ],
  "exclude": [
    {"name": "unfixed_timer", "rect": [600, 18, 70, 24], "reason": "Capture clock cannot yet be frozen"}
  ]
}
```

排除矩形总面积的并集不得超过全图 20%，任何命名检查区至少要保留 80% 像素；此上限不能通过
配置调高。所有排除项、理由、覆盖率都会写入报告与遮罩图。动态区域应优先固定后检查；被排除
的区域仍然属于未验证项，不能据此宣称整幅画面一致。原始差异图保留排除区域的差异。

## 指标与证据

- `overlay.png`：参考与实机各 50% 的叠加图，便于观察错位边缘。
- `difference.png`：未归一化的 RGBA 最大通道绝对差，0–255，包括被排除区域。
- `heatmap.png`：固定 8 倍差值强度，红色为差异，蓝色为明确排除区域；不针对每张图自动拉伸强度。
- `coverage_mask.png`：白色检查、黑色排除。
- `report.json`：输入路径及哈希、变换、阈值、全局/分区误差、局部最差块、排除率、命令和证据图哈希。

MAE/RMSE 使用 0–255 编码 RGB 值，alpha 另行统计并参加变化像素判断；不以恒定 alpha 稀释 RGB 误差。
PSNR 完全相同时为数学无穷，JSON 以 `psnr_db: null` + `psnr_infinite: true` 表示。
SSIM 为 7×7 均匀窗口亮度 SSIM（小区域相应缩小窗口），使用总体矩而非样本校正，只有完全未遮罩
窗口计入。它不是感知模型或语义相似度；颜色变化还由 RGB 指标直接检查。

默认严格阈值：MAE ≤ 0.25，RMSE ≤ 1，平均 SSIM ≥ 0.999，单像素任一通道差值 > 2 视为变化，
变化比例 ≤ 0.1%；每个 32×32 块的 RGB MAE ≤ 1、变化比例 ≤ 1%。全局和每个命名区域都必须通过。
局部块门禁用于防止小边框、图标或文字丢失被大面积相同背景稀释。

阈值可在配置的 `thresholds` 对象中显式指定，允许名称见脚本 `DEFAULT_THRESHOLDS`。报告标明
是否偏离默认值。调宽阈值是验收标准变更，应附具体理由并让总控审查，不能仅为让失败转绿。

报告分类 `pixel_identical` 仅表示同尺寸、无缩放、无遮挡的解码像素完全相同；
`within_explicit_tolerance` 表示在明确阈值与覆盖区域内通过，绝不等于逐像素一致；
`mismatch` 表示至少一个检查失败。无法比较则退出 2，不产生通过结论。

## 当前能力边界

这是确定性截图差异检查，不证明游戏整体可玩性、不证明未捕获动画帧、不证明语义或美术意图一致。
生成设计稿常含不存在的文字、复杂插画构件或不同视角；这些必须真正实现、替换为经批准的可实现
设计，或明确列出未完成，不能靠对齐、宽阈值和大遮罩抹掉。JPEG 压缩、抗锯齿、字体栅格化和
跨 GPU 差异可能造成严格门禁失败，应留报告逐项处理。所有最终通过仍需要人工观看叠加图、热图，
并独立确认颜色、间距、阴影和动态状态。

此文档和工具本身不表示目前项目的设计稿与实机已经通过一致性验收。

## 2026-11-17 初始差距测量

总控指定参考 `docs/production/reference/combat_target.png`（1672×941）与改前截图
`docs/production/reference/combat_before.png`（1280×720）。原图不变，显式 letterbox 将参考
等比缩为 1279×720，右侧补 1 像素透明边；边缘仍参与计算，不设任何动态遮罩。

```powershell
build/visual_venv/Scripts/python.exe tools/visual_compare.py docs/production/reference/combat_target.png docs/production/reference/combat_before.png --letterbox-reference --config build/visual_acceptance/before/regions.json --out build/visual_acceptance/before
```

结果为 **FAIL / mismatch**（退出 1），输出在 `build/visual_acceptance/before/`：

| 检查范围 | MAE（0–255） | 结论 |
|---|---:|---|
| 全图 | 34.1963 | 失败 |
| 左上 HUD `[0,0,400,150]` | 41.7735 | 失败 |
| 右上 HUD `[880,0,400,150]` | 29.5024 | 失败 |
| 左下 HUD `[0,570,400,150]` | 44.3557 | 失败 |
| 右下 HUD `[880,570,400,150]` | 44.0346 | 失败 |
| 中央世界 `[300,150,680,420]` | 39.5841 | 失败 |

全图 RMSE 55.2174、SSIM 0.471644、变化像素 99.9774%、未遮罩覆盖率 100%。这是设计差距
测量，不是同帧游戏回归：人物、敌人、场景状态与文字还未统一。算法没有证明这些状态可比；
不可用此数值直接推断“完成了百分之多少”。叠加图已人工查看，可以明确看见 HUD 框体/位置、
技能按钮、角色与花地尺寸等差异。后续应逐一实现再用固定捕获条件重新测量。

工具测试：16 项通过，覆盖同图、位移、变色、缺边、小细节、显式缩放/补边、alpha、
遮罩滥用、区域门禁、报告哈希、退出码和输入文件保护。没有修改任何游戏运行时代码或参考图。
