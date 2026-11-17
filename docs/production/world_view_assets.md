# 俯视世界素材与来源（2026-11-17）

用户批准的新世界方向保存在 `reference/world_view_target.png`，原始尺寸
1672×941；来源与 SHA-256 在同名 JSON。此图用于世界视角、物体比例、地表层次、
接地关系的验收；HUD 仍由原有 UI 生产任务维护。

| 运行时素材 | 来源 | 使用位置 |
|---|---|---|
| `stages/meadow/props/art/purple_tree.png` | OpenAI imagegen，以批准图制作分离物体图集 | 树木预制场景，树根碰撞 |
| `rock_cluster.png`、`low_rock.png` | 同批 OpenAI imagegen | 岩石预制场景，底部轮廓碰撞 |
| `blue_shrub.png`、`flat_stone.png` | 同批 OpenAI imagegen | 无碰撞灌木；初版平石现为备用 |
| `flat_stone_0.png` 至 `flat_stone_5.png` | OpenAI imagegen 按批准图补生成六种不规则平石 | 22 块石板路，使用六个独立预制场景并变化尺寸与角度 |
| `small_flowers.png` | 同批 OpenAI imagegen | 备用独立花簇预制场景，当前地图不实例化 |
| `pixellab_soil.png` | PixelLab `create_image_pro`，任务 `f7b8f922-f8de-41fd-a00a-114c7eff31a2` | BloomField 地表 shader 的实际纹理输入 |
| `pixellab_rock.png` | PixelLab `create_image_pro`，任务 `276b268a-7b34-4bc6-bc20-5cef37af73df` | 三处小岩石地标，带碰撞 |

OpenAI 源图及提取边界见 `assets/_source/openai/world_view/provenance.json`；
透明 PNG 从分离图集裁取，仅裁边和添加透明留白，不以截图冒充运行时资产。
第二批石板的原始图集、裁切、逐图 SHA-256 见同目录 `stone_variants.json`。
PixelLab 原始请求、回执、任务状态、下载输出保存在
`assets/_source/pixellab/2026_11_17_world_view/`；两张运行时图片与原始输出逐字节相同。
两项任务各请求 10 generation units，具体计费以账号回执为准。

均为本次用户授权生成的 AI 素材，无新增第三方下载包。
PixelLab 既有来源/条款核验记录见 `docs/licenses/pixellab_2026_11_17.md`；
此文不替代账号订阅核验，Steam 发行仍需如实披露预生成 AI 图像。

角色与敌人继续使用已接入的 PixelLab 动画库。没有将主角改成四向精灵：
当前角色保持左右朝向，场景采用统一斜俯视地面与脚底锚点。

## 结构与碰撞约定

`NightWorld`、`MeadowScenery`、`EnemyPool`、`Lamps` 开启嵌套 Y 排序；
各角色和地标以脚底/落地底边为排序锚点。场景中的树/石预制件同时包含
Artwork 和 Solid/Footprint，移动地标时美术与碰撞整体移动。
树只挡树根和树干，树冠可以从后方穿行；灌木、花、石板路不阻挡。

新版 `game/night` 世界使用物理层 **1 = 场景实心障碍**。
`WorldMover` 自身 layer=0、mask=1，不引入角色之间的刚体互撞。
旧 `game/run` 架构的层命名与旧场景未修改，不能将两个世界的层定义混用。

角色根节点保留 Node2D 接口，子组件 WorldMover 使用 CharacterBody2D
连续扫掠并沿法线滑动，解算后恢复局部零锚点，由父实体应用位移。
普通行走、击退、童虎冲刺经过同一解算。敌人遇墙后按确定性方向沿边绕行，
每 0.2 秒检查能否直接恢复追击；对象池复用时重置绕障状态。

对象池禁用父节点 process 后，WorldMover 使用 KEEP_ACTIVE 保留物理空间注册，
避免同帧取出、移动时出现空 space。其 layer=0，因此休眠 body 不挡其他实体，
也不主动处理任何帧回调。出生检测直接查询场景 shape，不依赖对象池延迟激活。
普通出生和 Boss 环形召唤均避开树石，候选点失败时不放进障碍。

## 可复验入口

- `tests/test_world_obstacles.gd`：四面阻挡、4px 薄墙的 900px 单步冲刺、沿边滑动、
  树冠穿行、静止目标绕石追击、确定性池复用、出生避障、独立形状资源、同帧池复用。
- `tools/capture_world_view.gd`：加载实际主场景，受控种子/32% 实际花格/19 个敌人位置，
  四盏灯实际点亮，关闭教学；通过 `.py` 包装器固定 ANGLE + Dummy audio，输出
  `docs/reviews/2026_11_17_world_view/` 的实际渲染与固定相机前后遮挡截图。
  属于验证夹具，不是自然游玩的战斗录像。
- `tools/visual_compare.py`：以相同 1672×941 比较批准参考与实机，保留全部像素，
  不裁剪、不缩放、不调色、不放宽默认阈值；差异报告不等于完成度百分比。

## 总控复核结论与剩余工作

总控已复核 `9ad5ed2` 的碰撞测试和树前/后、石前/后实机图：无碰撞或 Y 排序阻塞。
后续外观修正改善了石板重复、密集叠压、青色花区底斑和灯状态不一致。
视觉仍未获完整通过：批准图有更连续的低矮草叶底层，当前花簇间及普通地表仍有
较多裸地；花带边缘与光色仍有差异。已交总控协调视觉只读复核，不能称为完整还原。

`before_visual/` 使用临时源码副本，将五个世界外观文件恢复为 `9ad5ed2`，
其余 UI、最新版夹具和 ANGLE 渲染后端与 after 保持一致；具体覆盖文件见
`docs/reviews/2026_11_17_world_view/before_visual/baseline_source.json`。
