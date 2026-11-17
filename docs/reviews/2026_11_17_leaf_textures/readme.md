# A/B 透明低叶纹理试产与实机记录

本轮实现提交：`ad57c0e`。视觉peer结论见
`docs/production/leaf_texture_candidate_review.md`：**保留纹理及采样方向作为工作基线，
P0-A/B整体仍未通过**。不回退星形，不扩产四变体；生产版本保持稳定供总控整合。

## 素材与来源

- A：`stages/meadow/ground_cover/low_leaves_a.png`，256×192 RGBA，约7片错位交叠叶。
- B：`stages/meadow/ground_cover/low_leaves_b.png`，256×192 RGBA，约15片组成疏密不等双簇。
- `low_leaves_atlas.png`：512×192，共享图集，左A右B。每格四周至少16px alpha=0留白。
- 使用 **OpenAI built-in imagegen** 分别生成两张，未用CLI；原批准世界图仅作画风/视角参考。
  完整两条prompt、原图、裁切/缩放/透明留白说明、哈希在
  `assets/_source/openai/low_leaves/prompts.json` 与 `provenance.json`。
- 只做alpha轮廓裁边、等比Lanczos缩小与透明留白，没有重画/调色/替换alpha。
  不是从参考截图抠地表，也没有地块、花或光晕底座。按项目规则发行时披露AI生成素材。

## 接入范围

复用BloomField地面共享材质；不增加逐叶Node。A实际宽约24–44px，B约46–72px，
以1672×941、原相机缩放计算；角度仅±6.9°。图集显式UV边界和透明保护避免串色。
保留世界坐标散布，A铺少量裸地，B由真实成长mask的邻域增强花缘；贴图alpha决定轮廓。
新层位于地面和成熟花/石路/实体之间，草地图不再叠加旧解析叶形；洞穴维持原行为。

冻结成熟花48–70尺寸、4/5抽样和1311/4096夹具花格；未改奖励、几何、碰撞、HUD、
地面/灯光颜色参数或有效光照半径。新叶本身通过现有light值接受冷暖，不预烘焙夜色。
材质绑定在 `.tscn` 中，操作见 `scene_operation.json`，源码哈希见 `source_hashes.json`。

## 验证和边界

- 两张样本尺寸、alpha边界与16px最小留白通过，见 `alpha_validation.json`。
- 1672×941与1280×720实际捕获均退出0、无诊断，见两个 `capture_report.json`。
- 独立地表测试80世界单位/92像素平移和回位的最大RGB通道误差均0；本次退出无诊断。
  这是固定变换的空间稳定性验证，不覆盖所有相机位置、亚像素闪烁或硬件性能。
- lint、validate均0 error、0 warning；记录在 `lint.log`、`validate.log`。
- 参考对比仍为mismatch：MAE22.9261、SSIM0.4888，默认阈值、全像素覆盖、无变换。
  数值比前版略差，保留报告，不称为完整还原或通过。
- 没有有效性能结论，不以共享材质或静态截图推断帧率。

## 已知欠项与下一轮顺序

当前48/64世界单位网格最多各一簇，B的抖动空间小，造成近水平排布、较均匀的
“撒贴纸”观感；外围独立B尚未填合花群之间的裸地裂口。
按总控要求，等综合截图/性能窗口完成后，再只做大尺度疏密团块与花缘两三簇的
错位局部搭接；不全局加密、不大角度旋转、不增加变体、不混改光色或道路。

**单独的采样待办**：图集当前 `mipmaps/generate=false`，shader虽声明
`filter_linear_mipmap`，导入纹理尚无mip链。后续应单变量启用并检查小尺寸及连续运动
边缘；整数滚屏误差0不能替代这一检查。此项不能与分布改动混在同一对照中。
