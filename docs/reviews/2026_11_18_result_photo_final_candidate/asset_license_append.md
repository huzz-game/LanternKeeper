
### 2026-11-18 结算保存花海图按钮

- `ui/run_end/reference_result/photo_button/art/photo_icon.png`：从已批准的 AI 界面原稿
  `docs/production/reference/result_victory_landscape_proposal.png` 的 `(375,714,49,42)`
  区域保留原始 RGB，叠加项目另行绘制的几何覆盖率 alpha；不是恢复原始透明图层。
  原稿 SHA256 为 `fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`；
  图标 SHA256 为 `f7ec59a647187fca6553bed87f37708a15a1520e2853c83a1f7941aac66daca2`。
  采用原稿像素的版本没有重新生图或下载第三方素材；未采用先前被拒绝的生图候选。
- Photo 局部字体资源复用既有 Noto Sans SC 与 weight550，只设置本按钮字号和基线，
  不替换全局字体。图标导入保留 `process/fix_alpha_border=false`，导入 RGBA 已核对一致。
- 来源及轮廓见 [原稿图标记录](reviews/2026_11_18_result_photo_icon_direct/README.md)，
  五个资源文件、四态双尺寸输入/导出验证及所有失败链路见
  [Photo 最终候选](reviews/2026_11_18_result_photo_final_candidate/README.md)。
  按既有预生成 AI 内容规则披露。本次只接受 Photo 局部修正；完整页面严格原稿比较仍未通过。
