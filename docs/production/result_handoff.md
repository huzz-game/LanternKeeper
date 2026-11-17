# 结算视图数据接口（整页等待独立横版批准稿）

2026-11-17：最新用户纠正覆盖原三联稿的布局解释。本提交不含整页场景、不接入主应用、
不声称两尺寸视觉通过。保留三联稿的图标语义；完整 16:9 页面获批后再布局。

预定独立视图 API：`fill(data: Dictionary)`、`focus_default()`、`snapshot() -> Image`；
意图 `command_requested(action: String, value: String)`，action 为 `photo` / `retry` /
`return` / `revive` / `discard_unsaved`，value 留空。视图不写模型、不结算、不保存存档。

| fill 字段 | 来源与含义 |
| --- | --- |
| victory, elapsed | bool、实际局内秒数 |
| bloom_ratio, kills, reward | 花率 0..1、净化数、实际预计结算星砂 |
| saved | 只使用 session.settled，不从 UI 或错误字符串推断成功 |
| can_revive | 控制器判定的真实复活可用状态 |
| save_error | 实际保存错误；显示及完整 tooltip，不能隐藏 |
| can_discard_unsaved | 控制器授权的明确不保存退出入口 |
| progress, cave | 本局 field.progress 的 PackedFloat32Array 与洞穴标志 |
| arts, wicks | 真实装备的 Array[Dictionary]，共享槽字段见下文 |

`result_data.gd` 纯展示适配器实现深拷贝、统计短文案、保存状态、空槽补齐和花海数据校验。
花海校验时把目标 FlowerMap 的 `field.grid_width * field.grid_width` 传入，当前为 4096。
校验成功后调用既有 `ui/night/flower_map.tscn` 的 `present(progress,cave)`，照片使用其
`snapshot()`；不以插画或生成花海代替真实数据。无有效数据则显示无数据状态并禁用 photo。

装备复用 `ui/common/equipment_slot/equipment_slot.tscn`：Button 根，`present(data)`，
字段 id/name/description/rank/kind/awakened/recipe_id/recipe_name/recipe_description。
适配器保留这些字段，四槽不足补可聚焦空槽，额外数据不静默截断。图标由共享槽内部
NightIcons.texture_for(id) 提供；适配器不持有替代贴图。详情由槽 detail_requested(data)
连接到最终场景的详情区。

胜利、普通失败、可复活失败、保存失败必须独立检查。saved=false 从不标记已存档；
可复活时提示结束本局后领取；明确丢弃按钮仅在未保存且不可复活且控制器允许时显示。
retry/return 仍由主控制器执行保存重试，不能因出现 discard 就移除原操作。

验证：隔离临时 APPDATA，3 tests / 27 assertions；静态 lint 与目录局部 validate 均 0 error / 0 warning。
整页、F6、两尺寸截图及焦点布局等待横版参考批准，未执行、未宣称通过。
