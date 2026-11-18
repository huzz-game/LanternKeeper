# 分阶段 watchdog 离线审阅稿

状态：**协议与 Python 监管器可审阅；尚未接入正式自然链；禁止据此宣称引擎验收通过。**
当前交付只运行 Python 单元测试和合成 Python 子进程，不启动 Godot、不读取或写入玩家存档。

## 时钟与边界

| 阶段 | 起点 | 有界条件 | 终点 |
|---|---|---|---|
| startup | 主机 monotonic，创建进程前 | 60 秒 | 有效 `ready` 标记 |
| gameplay | 原驱动 `_started_usec` | 引擎单调时钟 **140 秒** | 有效 `finished` 标记 |
| shutdown | 主机接收 `finished` | 30 秒 | 一份匹配的 `PROGRESSION_RESULT` + 无诊断的退出码 0 |
| restart/readback | 未来链验证器独立调用 | 保持原 45 秒 | 原存档、菜单、连续性验证通过 |

收到 ready 时扣除 `engine_usec - game_started_usec` 已消耗的游戏时间，
主机 gameplay deadline = ready 接收时间 + 剩余游戏预算 + 1 秒输出传输宽限。
这 1 秒只允许交付结果，**不扩展引擎的 140 秒预算**。
完成标记的引擎时间差 > 140 秒时，原报告照样保存，但技术结果为失败、不得记胜场。
原驱动先检查结算页再检查 wall limit 的顺序保持不变。

主机无法从 stdout 接收时间精确推断进程间时钟偏移和传输时延。
因此分别保留引擎时间和主机接收时间，不把它们混成“实际启动耗时”。
启动/游戏/退出的主机 deadline 使用 `now >= deadline` 判超时；
引擎完成时间恰等于 140 秒允许，超过 1 微秒也不允许计入成功。
进度心跳不会刷新 deadline；迟到、重复、乱序、异 attempt、非法 JSON 均不能挽救失败。

单次监管最长配置预算为 60 + 140 + 1 + 30 = **231 秒**，
强制清理另外保留原 `stop_process_tree` 的至多 10 秒 wait。
轮询间隔 20 ms；这是用户态 deadline 监管，不是操作系统硬实时保证。
进程创建、系统调用或系统调度本身停滞不能由同一线程精确打断。
未来每批最多两次新尝试，建议独立批上限 **620 秒**：
2 × (231 + 10 清理 + 45 readback + 10 readback 清理) + 28 调度/核验余量。
准备、导入必须在尝试前单独完成，不能挤入游戏阶段或暗改 140 秒。

## 代码与事件协议

- `protocol.py`：纯状态机，拒绝无 result 的退出和带错误的协议；输出 `technical_ok` 与原应用结果。
- `runner.py`：单次子进程监管库，无命令行入口、重试、链账本编辑或存档注入。
  使用原 Windows Job / 进程树清理。每次须新建证据目录，原始 stdout/stderr 分开保留。
  输出合计 32 MiB 上限、单行 4 MiB 上限；没有完整换行的最终输出视为截断。
  stderr/原始 stdout 仍经原 `release_gate.verify_output` 检查，退出码 0 不能掩盖 SCRIPT ERROR。
- `driver.gd.template`：薄继承适配器，只增加 ready/finished 标记；原驱动负责全部行为和结算。
  用 `.template` 后缀明确表示**未导入/未编译**，不伪造 `.gd.uid`。
  最终冻结后在新 QA 快照内落地 `.gd`、生成真实 UID，再进行引擎校验。
  meadow 适配器只替换第一行 extends；两者都不得复制或改写 `_drive`。

每行 `LK_PHASE ` 后为 JSON 对象，公共字段：
`protocol=lantern_phased_watchdog_v1`、`attempt_id`、`event`、`engine_usec`（整数微秒）。
ready 附加 `game_started_usec`、`gameplay_limit_usec=140000000`；
finished 附加原始 `reason`、布尔 `completed`。
完成后的原 `PROGRESSION_RESULT` 必须与 finished 的 reason/completed 一致，
且 victory 必须与 reason 一致。不伪造第三个退出标记，以操作系统进程退出为准。

**技术正常退出不等于通关。** 自然 defeat 可以 `technical_ok=true`，但仍然是败局，链立即停止。
`progression_validated` 始终为 false：新链上层仍须调用原完整 transition 校验、保存完整报告、
重启 readback、校验菜单与磁盘存档，之后才能把一局记录成 earned victory。
墙钟超限、simulation_limit、配置错误、启动/游戏/退出超时都是技术失败，不能重试替换。

## 离线检查

```powershell
python -m unittest discover -s tools/tests/phased_progression -p 'test_*.py' -v
```

合成子进程伪造的是协议测试时钟，没有运行 140 秒游戏，不能作为自然游玩证据。
Godot parse/import、真实 stdout 刷新、继承 async 调用、真实正常退出与 readback 接线尚待冻结后验证。
当前没有新链启动器；最终 source commit 和 QA manifest 未固定前，不应生成新链运行账本。

## 新链继承与启动提案

历史源版本：`cca4deefa219392ba9c75681fb4ea1a5775775ee`。
旧 crystal 链固定为 **stopped_technical**，第 8 层 seed 1134 外层 150 秒超时。
绝不重开、改状态、补结果、改存档或把之后的尝试写回旧链。

| 历史证据 | SHA-256 |
|---|---|
| meadow 完成账本 | `d99e2f06844778bc904dd38987011f1bc9024d8009ad390fdb1c0f4d2309d3d1` |
| meadow 完成存档 | `8c87390cd906b01e67060741dfd65531cc96abbd28eda22d4ba17e3b8d33a9eb` |
| crystal 停止账本 | `2988b47d2ecc7b15e5730c0b12717c46d8c0f76252f521f26d9fbcd1cecb388a` |
| crystal 最后 earned 存档 | `56ad0fe5a8fbf0cc1c4b36d520129c05b62cfdac1f47c5c70298b9478ebd6121` |

**建议主验收链**：最终集成冻结后，全新独立 userdata，由真实新档重新赚取
meadow 1–10（seed 1117–1126，原华灵购买策略）→ crystal 1–10（seed 1127–1136）。
输入策略、升级选择、种子、自然胜负规则不变。旧失败仅作为历史关联，不导入旧胜场。

**可选独立迁移验证链**：逐字节复制旧 meadow 完成存档作为新链明确声明的跨版本父存档，
从 crystal 1 开始，保留同一 seed 序列。必须标记 `cross_version_parent=true`，
不能称为“最终版本从零通关”。旧 crystal depth 7 存档只能另作迁移/诊断分支，
不能从 depth 8 接着跑并声称新版本已经通过 crystal 1–10。

启动前必须冻结并记录：新 chain ID、完整生产 commit、QA 文件清单和内容哈希、
协议/预算、唯一 attempt ID、每局期望前态的完整 payload 与磁盘哈希、继承模式和父证据哈希。
把 GDScript 适配器物化进独立快照、完成 import/parse/validate 和合成生命周期接线验证后，
再由主协调任务启动正式尝试。单批仍至多两次；自然败局或技术失败立即封存，不替补。
本提案没有执行存档复制，没有创建正式新账本，也没有启动自然局。
