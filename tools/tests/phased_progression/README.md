# 分阶段 Watchdog 引擎接线与新自然推进链

状态：**`protocol.py`、`runner.py`、`phased_chain.py` 及离线/引擎接线测试已就绪；默认离线，需显式 `--execute` 方可启动引擎。**

## 时钟与边界

| 阶段 | 起点 | 有界条件 | 终点 |
|---|---|---|---|
| startup | 主机 monotonic，创建进程前 | 60 秒 | 有效 `ready` 标记 |
| gameplay | 原驱动 `_started_usec` | 引擎单调时钟 **140 秒** | 有效 `finished` 标记 |
| shutdown | 主机接收 `finished` | 30 秒 | 一份匹配的 `PROGRESSION_RESULT` + 无诊断的退出码 0 |
| restart/readback | `phased_chain.py` 独立子进程 | 保持原 45 秒 | 原驱动 `readback_only` 校验菜单与磁盘存档通过 |

收到 `ready` 时扣除 `engine_usec - game_started_usec` 已消耗的游戏时间，
主机 gameplay deadline = `ready` 接收时间 + 剩余游戏预算 + 1 秒输出传输宽限。
这 1 秒只允许交付结果，**不扩展引擎的 140 秒预算**。
完成标记的引擎时间差 > 140 秒时，原报告照样保存，但技术结果为失败、不得记胜场。

单次监管最长配置预算为 60 + 140 + 1 + 30 = **231 秒**，
强制清理另外保留 `stop_process_tree` 的至多 10 秒 wait。
每批最多两次新尝试，独立批上限 **620 秒**，单次启动前要求剩余预算 ≥ **296 秒**
（231 + 10 清理 + 45 readback + 10 readback 清理）；预算不足则写入 `batch_stop` 并保持 `ready`，绝不缩减单局或重启时限。

## 模块职责与引擎接线

- `protocol.py`：纯状态机，拒绝无 result 的退出和带错误的协议；输出 `technical_ok` 与原应用结果。
- `runner.py`：单次子进程监管库，保留独立 `stdout.log` / `stderr.log` 原字节流与 `release_gate.verify_output` 诊断校验。
- `driver.gd.template`：薄继承适配器模板，不伪造 `.gd.uid`，不覆盖 `_drive` 或 `_choose_upgrade`，且显式拒绝 `readback_only=true`（`readback_requires_original_driver`）。
- `phased_chain.py`：新链准备、引擎初始化与分批执行协调器：
  1. **QA 快照物化（`prepare_offline`）**：从指定 Git commit 提取冻结源码至独立临时工作区，生成 `game/night/qa_phased/meadow_phased_driver.gd`（仅首行 `extends` 指向 `progression_driver.gd`）、`game/night/qa_phased/crystal_phased_driver.gd` 与 `game/night/qa_phased/driver_parse_probe.gd`，写出 `production_manifest.json`、`qa_manifest.json`、`materialized_manifest.json`、`input_manifest.json`，**不预先伪造任何 `.uid`**。
  2. **引擎初始化门禁（`initialize_engine`）**：在隔离用户目录（Windows `APPDATA` / macOS `HOME`+`CFFIXED_USER_HOME` / Linux `XDG_DATA_HOME`）下执行 `Godot --import` 生成真实 `.gd.uid`，并依次通过 `lint_project.py`、`validate_project.py --warnings-as-errors` 与正常入口 `driver_parse_probe.gd`（真实 Autoload 环境加载校验 + `AudioManager.shutdown` 无泄漏退出），锁定 `source_manifest.json`。
  3. **完整结算与重启回读校验（`run_phased_case`）**：由 `runner.run_supervised` 执行自然局；当 `technical_ok=true` 时，进一步调用 `verify_progression` / `verify_crystal` 的 `validate_transition` 核对全字段持久化增量，核验磁盘 `lantern_profile.json` 哈希，并启动第二个独立 Godot 进程（使用原 `progression_driver.gd` / `crystal_driver.gd` 的 `readback_only=true`）校验真实出征菜单解锁状态与存档未变，全部通过后才将单局记为 `progression_validated=true`。

## 链模式与历史隔离

原 crystal 链（`cca4deefa219392ba9c75681fb4ea1a5775775ee`，`20261118_041809_6464`）固定保持 `stopped_technical`，绝不续写、改状态或补跑。新链使用独立 `schema=lantern_phased_earned_chain_v1`：

1. **`--chain-mode fresh_twenty`（主验收链，默认）**：`cross_version_parent=false`、`from_zero_final_build=true`，全新隔离 userdata 从零连续推进 `meadow 1–10`（seed `1117–1126`，真实碎片解锁花铃）→ `crystal 1–10`（seed `1127–1136`），共 20 局。
2. **`--chain-mode crystal_migration`（跨版本父存档迁移链）**：需显式传入 `--parent-ledger` 与 `--parent-save`，校验已完成的 10 连胜草坡账本与存档 SHA-256，显式标记 `cross_version_parent=true`、`from_zero_final_build=false`（不得冒充最终版本从零双地图通关），推进 `crystal 1–10`。

## 检查与用法

```bash
# 1. 离线协议、监管器与链编排测试（44 项，不启动 Godot）
python3 -B -m unittest discover -s tools/tests/phased_progression -p 'test_*.py' -v

# 2. 含真实 Godot 引擎物化、UID 生成、strict validate 与 readback 守卫测试
GODOT_BIN=/path/to/Godot python3 -B -m unittest discover -s tools/tests/phased_progression -p 'test_*.py' -v

# 3. 离线准备新链快照与账本（不启动引擎）
python3 tools/tests/phased_progression/phased_chain.py --prepare-offline HEAD --chain-mode fresh_twenty

# 4. 在独占引擎窗口执行 1–2 局（首次自动完成 import / lint / validate / parse_probe）
GODOT_BIN=/path/to/Godot python3 tools/tests/phased_progression/phased_chain.py --resume <ledger.json> --runs 2 --execute
```
