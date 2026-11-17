# PixelLab 实际接入核对表

核验日期：2026-11-17。只读检查 `game/night/night_world.tscn` 的场景、脚本、资源引用链；
未修改角色、地图、场景、碰撞或玩法代码。引用链与关键文件 SHA-256 保存在
`pixellab_runtime_audit.json`。本表区分可达资源与备用资产，不以源包或 gallery 存在替代接入。

## 结论

当前新版 NightWorld 实际引用本批 **17 套 PixelLab 动画库，提供 27 段可选动作**。
另外 **晶石、宝箱 2 套库 / 2 段动画仅在素材展示场景使用**。
**本批 PixelLab tilesets、独立 tiles 和生成地图没有接入新版 NightWorld。**
当前运行的地面、花地、石头、树木和灌木仍是已有图集与场景布局。

| 分类 | NightWorld 实际引用链 / 使用方式 | 状态 |
|---|---|---|
| 四名英雄 | NightWorld → LanternHero → 按 character id 选择四套 `animations/frames.tres`，idle/walk/cast | 已接入，4 库 / 12 动作 |
| 十种敌人 | NightWorld → EnemyPool → ShadowEnemy → 按 enemy id 选库；round 映射 shadow，其余按同名目录 | 已接入，10 库 / 12 动作；含 eye blink 与 witch cast |
| 街灯 | NightWorld/Lamps 的四个 StreetLamp 实例 → FrameAnimator → street_lamp 的 flicker；点亮后 tick 推进 | 已接入，1 库 / 1 动作 |
| 萤火、蒲公英弹体 | NightWorld → GlimmerShot 池 → FIREFLY / DANDELION 库；star 仍使用原图标 | 已接入，2 库 / 2 动作 |
| PixelLab 晶石 shimmer | `entities/pickups/crystal/animations/frames.tres` 被 gallery 引用；NightWorld/Crystals/Artwork 仍用 `world_props.png` 第 5 格 | 动画未接入实际地图；不能将现有静态晶石称为本批动画 |
| PixelLab 宝箱 open | `entities/pickups/chest/animations/frames.tres` 被 gallery 引用；NightWorld 静态引用链不含该库 | 未接入新版世界；旧版其它宝箱场景不构成此库的接入证明 |
| 两套 PixelLab 过渡地形 | `docs/reviews/2026_11_17_pixellab_samples/` 的 night_to_bloom / night_to_stone | 备用评审，无 NightWorld 资源引用 |
| 32 张 PixelLab 独立 tile | 同目录 night_variations / bloom_variations | 备用评审，底色一致性待处理，无 NightWorld 资源引用 |
| 三张 PixelLab 地图 | 同目录布局 JSON、预览与服务端导出 | 备用布局，无运行时读取链；ZIP 内 1×1 占位图不是完整地图 |
| 当前实际地面 | NightWorld/BloomField → Ground ShaderMaterial / BloomField.GROUND → `stages/meadow/ground_atlas.png` | 已有地面图集，非本批 PixelLab tileset 替换 |
| 当前实际花地 | NightWorld/BloomField.flower_texture → `stages/meadow/flower_clumps_broad.png` | 已有花簇图集，非本批 PixelLab tile 替换 |
| 当前石头、树木、灌木、路径装饰 | NightWorld/MeadowScenery → 场景内 Landmark Sprite2D → `stages/meadow/world_props.png` | 已有图集与静态布局，非 PixelLab 生成地图 |

## 碰撞与最新视角提案的边界

MeadowScenery 当前场景的地标为 Sprite2D，其脚本只做可见性和光照调制；
该场景没有为这些石头、树木配置物理碰撞体。素材显示正常与障碍碰撞正确是不同的验收项。
本次没有修复或验收碰撞，也没有将最新生成的视角提案写入运行时。

## 提交与冻结

- 素材基线：`a79fcde`。
- 主演员/街灯/弹体动画接入：`e2b31e0`。
- 映射文件序列化归一化：`398dd25`。已用 JSON 解析对比确认与先前版本数据完全相同，
  仅把 `content_id` 键移动到靠前位置，没有新增映射、改变帧、路径或动作。
- `runtime_mapping.json` 是导出清单，不是运行时资产注册器；29 个条目不代表全部被游戏引用。
- 角色与地图运行时文件保持交接后的所有权，本次仅提交本表、静态核对数据和上述元数据整理。
