# 选角／出征场景交接（2026-11-17）

入口：`res://ui/menus/reference_prepare/reference_prepare.tscn`。独立 F6 有完整代表性数据，不依赖 NightShell 填充才出现。所有按钮、标签、容器、纹理、焦点邻居和内部信号连接都在 `.tscn`，脚本仅填数据与发意图。此交付未改 NightShell 或应用模型。

## 已批准基准与素材

构图基准仍为 `docs/gdd/images/ui_02_hero_select.jpg`；人物采用批准的阿萤 C，以及已有花铃、星川、铜壶立绘。人物不是原稿中的旧角色。新增图片仅为原稿衍生的无 UI 背景和透明组件图集，均由内置 imagegen 生成，原输出直接保存，没有用原带字整图伪装可交互 UI。

`ui/menus/reference_prepare/art/manifest.json` 记录精确 SHA256、尺寸、来源及生成请求摘要。图集由 AtlasTexture 在 Godot 中取区域；地图名称、技能、人物名、出发文字均是真实 Label/Button。主线程需把两张新增美术登记进统一 `docs/asset_licenses.md`，并在商店 AI 内容声明中涵盖这些资产。此次没有外部素材下载，也没有修改共享图鉴/技能图标。

## 控制器接口

场景发出 `command_requested(action: String, value: String)`：

| action | value | 控制器职责 |
| --- | --- | --- |
| `hero` | `ah_ying` / `hua_ling` / `xing_chuan` / `tong_hu` | 选择已拥有角色或执行已有解锁流程，然后重新 fill |
| `map` | `meadow` / `crystal` | 应用地图选择或展示现有解锁条件，然后重新 fill |
| `depth` | 空字符串 | 按现有规则切换已解锁难度，再 fill |
| `mode` | 空字符串 | 在标准夜／长夜间切换，再 fill |
| `start` | 空字符串 | 走已有开局验证与启动 |
| `menu` | 空字符串 | 回主菜单；返回键和 pause 动作都发此意图 |

当前地图再次点击不发 `map`，防止旧控制器的 toggle 行为误切换。未解锁头像仍可点击，以便上层执行解锁流程；视图不扣货币、不变更存档、不负责验证解锁。所有状态以控制器下一次 fill 为准。外部连接为同一静态场景关系时写在宿主 `.tscn` 的 `[connection]`。

`fill(data: Dictionary)` 必须在节点 ready 后调用；`focus_default()` 可在重新显示后调用，将焦点交给出发。

```gdscript
prepare.fill({
    "heroes": [
        {"id": "ah_ying", "name": "阿萤", "subtitle": "提灯学徒",
         "passive": "萤火回复提升 50%", "owned": true, "selected": true},
        {"id": "hua_ling", "name": "花铃", "subtitle": "花灯守望",
         "passive": "由内容资源提供", "owned": true, "selected": false},
        {"id": "xing_chuan", "name": "星川", "subtitle": "星灯术士",
         "passive": "由内容资源提供", "owned": false, "selected": false, "cost": 250},
        {"id": "tong_hu", "name": "铜壶", "subtitle": "蒸汽灯傀",
         "passive": "由内容资源提供", "owned": false, "selected": false}
    ],
    "map_id": "meadow", "map_name": "萤火草坡", "crystal_unlocked": false,
    "depth": 1, "mode": "标准夜", "can_start": true,
    "active": "灯爆", "ultimate": "小太阳",
    "character_detail": "来自当前角色资源的完整技能说明"
})
```

`heroes` 按四个固定槽位顺序传入且仅一项 selected。`active`、`ultimate` 优先取顶层，也支持选中英雄条目中的同名字段。`character_detail` 用于中央人物 tooltip；头像 tooltip 展示姓名、副标题、天赋和解锁价格。`map_id` 推荐明确传入；缺省时仅由中文 `map_name == "晶石洞"` 推断 crystal，其余为 meadow。`mode` 是显示文字，不是内部枚举。示例价格仅示范接口，真实价格由现有模型提供。

## 验证证据

本机 Godot 4.7.2、gl_compatibility 下：

- 全仓 lint：0 error、0 warning；全仓 validate（warnings-as-errors）：0 error、0 warning。
- dispatcher inspect_scene：主场景与独立头像节点的父子路径和信号目标已核对。
- 独立运行：0 SCRIPT ERROR、0 warning。
- 1280×720、1920×1080：run_scenario 的 offscreen/zero_size/overlap 门禁通过，截图非空并人工查看。
- `checks/test_reference_prepare.gd`：2 tests、19 assertions 通过，覆盖真实静态连接、所有意图、重复地图不切换、锁定角色/地图、长夜、难度、禁用出发、填充数据不变异且不意外发信号。

证据位于 `build/visual_acceptance/prepare_{1280,1920}.png`、`prepare_{1280,1920}_result.json`、`prepare_tests.json`、`prepare_lint.json`、`prepare_validate.json`、`prepare_inspect.log`；build 为本地审查目录。

可重跑专项测试：

```powershell
$env:PYTHONUTF8 = "1"
$env:GODOT_BIN = "D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
python .agents/skills/godot/scripts/test/run_tests.py . --tests-dir ui/menus/reference_prepare/checks --framework mini --strict --timeout 45 --pretty
```

## 明确保留的差距

这不是像素一致验收通过声明。原稿有五个肖像，当前内容仅四个英雄；场景按真实四角色保持原稿左侧交错排列。原稿三条数值进度槽由当前游戏真实天赋／灯术／大招文字承载，难度和长夜以地图下方两木框控件保留。新阿萤 C 外形替换属于已批准组合；背景星点、花草和木纹经图像生成重建，无法保证与原参考逐像素一致。键盘焦点会多出明确的金色焦点框。以上功能差异应作为显式验收例外审查，不能通过大遮罩隐藏。

用原稿与最新 1280 截图运行严格数值比较（显式等比 letterbox、无裁切配准、无遮罩、覆盖率 100%）：MAE 33.9915、SSIM 0.4910，结果 **mismatch / 退出码 1**。报告、叠加与热图在 `build/visual_acceptance/prepare_comparison/`。这量化了上述批准组合及重建材质与原图的差距，不能宣称已满足用户要求的全部细节一致。原稿没有对应新角色与真实技能的精确同状态帧，此报告也不能充当同帧回归通过证明。

已验证两种 16:9 分辨率；超宽屏只用背景铺满和中央固定逻辑画布，尚未逐设备验收。控制器整合、真实解锁货币变化、完整游戏开局和返回流程由主线程接入后再验收；当前专项测试只证明视图意图正确，不替代应用流程测试。
