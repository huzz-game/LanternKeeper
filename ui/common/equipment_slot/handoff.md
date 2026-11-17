# 共用装备槽

入口 `res://ui/common/equipment_slot/equipment_slot.tscn`，根 Button，最小尺寸96×112。可放入任何横版页面的 GridContainer / HBoxContainer，宿主负责槽位数量、排列和焦点邻居。

本提交只包含可复用槽及组件审查页。根据用户最新纠正，旧三联稿只作为美术语言和图标语义参考；没有制作暂停整页，也没有把三个竖面板当作横版游戏布局。暂停/结算整页需等待各自独立16:9参考批准。

## 公共接口

```gdscript
slot.present({
    "id": "firefly", "name": "萤弹", "description": "追踪最近影团，逐级增加萤弹",
    "kind": "art", "rank": 5, "awakened": true,
    "recipe_id": "bottle", "recipe_name": "聚萤瓶",
    "recipe_description": "由当前模型提供真实配方说明"
})
```

- `present(data: Dictionary) -> void`：只复制并展示数据，支持 ready 前调用缓存。`kind` 为 `art` 或 `wick`；`id=""` 表示空槽。灯术等级显示限制在0–5，固定五点；灯芯显示数值徽章。`awakened` 只加额外徽章，不换基础图标。
- `detail_requested(data: Dictionary)`：鼠标悬停、键盘/手柄焦点进入、确认按下均发出独立字典副本。宿主在真实详情区域显示 name/description/recipe_name 等；此组件不创建弹窗、不修改装备或模型。系统 tooltip 同时保留基础解释。
- `get_item_data() -> Dictionary`：返回当前数据副本，便于只读审查。
- 空槽不 disabled，仍可聚焦；可访问名称为“空灯术槽”或“空灯芯槽”。未知非空ID显示问号而不是替换为相似物品。
- 宿主静态实例化时在 `.tscn` 连接 detail_requested。运行时实例化宿主才用代码连接。不要依赖内部节点路径；当前图标节点为 `Visual/Icon`。

所有图标均直接来自 `NightIcons.texture_for(id)` 原 Texture2D/AtlasTexture 对象，不重绘、不复制图片、不改变region。萤弹 `firefly` 使用 ability_icons 图集；聚萤瓶 `bottle` 使用 wick_icons 图集，互不替代。配方文本由调用方提供，组件不根据图标猜测配方。

## 验证

`preview.tscn` 是明确标注“非暂停页面设计”的组件审查页，含普通/觉醒/五级/空灯术/空灯芯/数值徽章及详情区域。槽背景和叠加装饰由 PanelContainer 管理，避免手排浮标覆盖其它槽；所有静态信号在场景中。

- 3个专项测试、78条断言：18物品逐个核对槽/HUD/升级卡/注册表的同一纹理对象；firefly与bottle不同；数据不变异；五级、空槽、灯芯等级和觉醒正确；实际方向键、实际手柄D-pad事件、Viewport鼠标移动更新详情。
- 1280×720、1920×1080 独立渲染与布局门禁通过，0 offscreen、0 zero_size、0 overlap；截图已查看。
- 本地证据：`build/visual_acceptance/equipment_tests.json`、`equipment_1280_result.json`、`equipment_1920_result.json`及同名PNG；代码检查/结构日志使用 `equipment_lint.json`、`equipment_validate.json`、`equipment_inspect_full.log`。
- 此处验证共享组件身份与交互；尚未把未批准的新暂停/结算布局接入应用，不能称整页视觉验收通过。

专项测试：

```powershell
$env:PYTHONUTF8 = "1"
$env:GODOT_BIN = "D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
python .agents/skills/godot/scripts/test/run_tests.py . --framework mini --tests-dir ui/common/equipment_slot/checks --strict --timeout 45 --pretty
```
