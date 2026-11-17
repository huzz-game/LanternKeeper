# PixelLab 素材生产状态

更新时间：2026-11-17。负责当前 PixelLab 素材对话。

最新实际接入核对：[PixelLab 运行时交接表](pixellab_runtime_handoff.md)。
当前 NightWorld 为 17 库 / 27 动作；晶石、宝箱动画仅 gallery 使用；
本批 PixelLab 地形、独立 tiles 和地图布局均未接入运行时。资源清单不等于接入清单。

**演员同步稳定，可冻结源码运行三种子自然首夜 QA。**
四个生产场景均已静态加入 `FrameAnimator` 并绑定 `target_path`；已 import，
独立生产演员 5/5 集成测试和主入口 180 帧运行通过，无 null Animator 或 SCRIPT ERROR。
当前 hero/enemy/street_lamp/projectile 的节点与脚本已经同步，可据此重新运行视觉采集。
测试使用独立 `APPDATA=%TEMP%/lantern_pixellab_validation/roaming`。
素材基线提交为 `a79fcde`；运行时接入已经通过完整验证，本对话不再改演员实现。

接入范围：四名英雄 idle/walk/cast，十种敌人 move，Boss 冷却重新开始时 blink/cast，
点亮街灯 flicker，以及 firefly/dandelion 弹体。Star 继续使用现有图标，池切换会重置图集格数。
通过 `visual_bounds` 按可见轮廓校准脚底，hero 可见高度为 130px；敌人使用旧图透明轮廓与
原 size 比例保持相对大小。原 Sprite2D 路径、材质、圆形 Aura、is_boss、状态与反馈 API 保留。
没有修改 night_shell / night_world / bloom；地形和晶石/宝箱地图接入由总控整合。

## 已确认规格

- 用户接受已展示的 PixelLab / MiniMax 像素样片，允许当前 HD2D 式视觉方向。
- 现有游戏使用 2D 场景。移动是全方向；角色、敌人的视觉只用一套原始朝向加 `flip_h`。
- 有明确侧向的主体按略俯视 3/4 朝右制作；啃花虫原图朝左，输入已镜像纠正。
- 正面蝙蝠、蛾、大眼睛维持原视角；不强制转成纯侧面，不生成四向/八向。
- 地面为正交方形俯视地块，不生成等距菱形、立体方块地砖。

## 本轮工作区与文件所有权

- 当前实际写入：`tools/pixellab_asset_pack.py`、`tools/export_pixellab_pack.py`、
  `assets/_source/pixellab/2026_11_17_v1/`、`docs/reviews/2026_11_17_asset_pack/`、
  本文件、美术/动效规范中的本次用户决策。
- 在视觉任务 `cc31177` 交接后修改 `entities/player/ah_ying/lantern_hero.gd/.tscn`、
  `entities/enemies/shadows/shadow_enemy.gd/.tscn`、`entities/pickups/street_lamp/` 和
  `entities/projectiles/glimmer_shot/`，新增帧动画组件、逐主体动画资源与集成测试。
- 地形接入会涉及 `game/bloom/bloom_field.gd/.tscn`；本轮暂不改这两个文件。
- 只提交本轮所属文件，不提交其它对话暂存或工作区改动。
- 总控指出 `is_boss()` 用 frame 推断身份的风险：本对话不修改 boss 身份判定或
  `core/data/night_content.*`；新增素材按敌人字符串 id 映射，绝不追加帧号来推断身份。
- 视觉一致性：原图完整保留；输入处理记录原文件哈希、图集格坐标、透明边界裁切与
  等比缩放。仅啃花虫为统一默认朝右而镜像。PNG 不重着色、不自动变换角色设计；
  预览的靛紫背景不写入透明素材。后续资源映射以 `plan.json` 和各任务 `sheet.json` 为准。

## 生成队列

计划保存在 `assets/_source/pixellab/2026_11_17_v1/plan.json`。
34 项任务全部完成并下载：原计划 30 项，加 4 次错误朝向重做。
最终导出 29 段动画（28 段新动画、1 段复用待机），352 张播放帧，19 个 SpriteFrames 资源。
另有 2 张精英独立造型。所有输出为 256×256 透明 PNG；图集格子也是 256×256。

- 四名玩家：待机、行走、施法；只生成一向，镜像提供反向。
- 十种当前敌人：基础团、蝙蝠、蛾、虫、雾团、骑士、大眼睛、织雾婆、熄灯精、剪影匠。
- 首领补充：大眼睛闭眼、织雾婆施法。
- 道具：街灯火焰、晶石闪光、宝箱开启。
- 弹体：萤火振翅、蒲公英轻摆。

## 已有资产与待接入事项

- 上轮已有两套 64px 过渡地形、32 张独立 tile、3 张地图布局。
- 独立 tile 底色尚不完全统一，不能宣称已无缝接入；本轮不覆盖现有手绘地面。
- 现有 `world_props.png`、`flower_clumps.png`、`ability_icons.png` 已覆盖当前地图装饰、
  花簇和八门灯术图标，复用，不重复生成。
- 伤害闪白、范围光波、圈光多边形、实际追踪/折射轨迹保留引擎程序化行为。
- 素材验证：已检查所有帧的尺寸、非空透明通道、唯一帧数，查看完整逐帧联系表。
  四段原版 `ah_ying_cast`、`moth_move`、`eye_move`、`witch_cast` 视角错误已拒收，
  对应 `_fixed` 重做保持脸部可见。导出工具只接受 `review_decisions.json` 明确通过的条目。
- 紫雾运动动画比输入色彩更鲜艳，已记录待游戏内配色评审；没有私自重着色。
- 四名角色各有 `idle/walk/cast`；十种敌人各有 `move`，eye 加 `blink`、witch 加 `cast`；
  street_lamp 为 `flicker`，crystal 为 `shimmer`，chest 为 `open`，firefly 为 `flutter`，
  dandelion 为 `float`。常规播放 12 FPS，单次动作不循环。
- 每个主体资源在 `entities/<player|enemies|pickups|projectiles>/<actor>/animations/frames.tres`。
  无损导出逐格核对源帧 RGBA 字节；具体映射及哈希在原始包的 `runtime_mapping.json`。
- `stages/asset_gallery/pixellab_gallery.tscn` 是可 F6 的独立动画展示场景；
  `components/sprite_frame_animator/` 是保留原 Sprite2D 的播放组件，已接入四类生产场景。
  组件本身不自行 `_process`，父级 `advance(delta)` 驱动，遵守暂停和对象池节奏。
- 生产角色、敌人、街灯与两类弹体已接入；晶石和宝箱库已备妥，地图侧接入由总控负责。
  使用明确 actor id 选库，保留 `$Visuals/Sprite2D`、flash material、朝向规则和反馈 API。
  根据透明轮廓而非 256 画布归一化；不改变碰撞逻辑，不以图集 frame 推断 Boss。
- 原 `flower_clumps.png` 第 0/1/2 格已有大朵粉/奶白/黄色花簇，适合目标参考的大花轮廓；
  当前视觉差距主要是屏幕占比/密度，建议视觉对话优先校正大小，不重新生成同类花。
- 授权与披露记录见 `docs/licenses/pixellab_2026_11_17.md`。

## 已知上轮导出限制

PixelLab 地图 ZIP 的 `map-composite.png` 是 1×1 占位图；上轮保存的
`*_preview_0.png` 才是实时渲染，`*_layout.json` 为可复现绘制指令。

## 本批验证与交付

- 静态 lint：0 error / 0 warning；Godot import 成功。
- validate_project：0 error / 0 warning；展示场景运行 180 帧无诊断。
- inspect_scene：展示场景根下 19 个 AnimatedSprite2D 与 Background；组件预览中的
  Animator 正确嵌套并引用根 Sprite2D。没有扁平化错误。
- 本批组件的 2 个行为测试通过：单次动画结束后恢复最新移动状态、保持镜像、对象池重置、
  单帧动作解锁、零 delta 不推进。
- 接入后全项目单元测试 59/59 通过，11 个测试脚本无失败或运行时错误；包含新增的
  5 个生产演员集成测试，验证全部角色和敌人 ID、池跨种类复用、Boss 动作和街灯激活。
- 接入后全项目 smoke：63/63 通过，无 error / warning；info 记录见 runtime/smoke.json。
- 并发 UI 任务新增升级卡图片后曾出现资源未导入错误；保留失败记录，刷新 import 后
  全项目 validate 0 error / 0 warning，未修改其他任务文件来绕过检查。
- 视觉任务真实引擎效果采集已通过，检查其中两张截图确认新演员、街灯与效果层正常。
  `runtime/gameplay_preview.png` 为灯阵场景原始截图，来源与 SHA-256 随同保存；
  它是受控引擎场景，不能替代自然首夜玩法验收。
- 检查日志和正反向 GIF 在 `docs/reviews/2026_11_17_asset_pack/`；这些检查证明资源可加载、
  播放组件行为正确，不证明主游戏画面与概念参考已一致。
- 本轮 34 项提交回执合计 69 个 generation units，包含 4 次重做；不含上轮样片和其他
  对话并发消耗。明细汇总见原始包 `cost_summary.json`，不以账号余额差推算本任务用量。
- `docs/asset_licenses.md` 与另一对话存在共享暂存改动，当前仅补充本批来源链接，
  提交本批时不夹带该文件；本批完整授权记录独立提交于 `docs/licenses/pixellab_2026_11_17.md`。
- **敌人 ID 特例**：`NightContent.enemies` 的基础暗影团 ID 是 `round`，对应本批
  `entities/enemies/shadow/animations/frames.tres`。其余九个敌人 ID 与资源目录名一致。
  `elite`、`shield`、`scissors` 是三个独立主体，不能再按旧 frame 5 绑定同一造型。
