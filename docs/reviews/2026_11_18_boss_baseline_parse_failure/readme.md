# Original Boss baseline: parse-entry failure

Execution used the previously prepared isolated snapshot `C:/Users/wps/AppData/Local/Temp/lk_boss_baseline_xwh1qmpx/source`, frozen production `cca4deefa219392ba9c75681fb4ea1a5775775ee` plus unchanged candidate `0fb6798`. The coordinator granted a separate exclusive engine window. No earned-chain snapshot or profile was used.

All 1276 manifest files matched before execution. The bounded headless import passed in 36.536 seconds. The next planned command, direct `--script res://tools/tests/boss_coverage_candidate/test_boss_lifecycle_candidate.gd --check-only`, exited 1 with `Compile Error: Identifier not found: NightProfile` at line 11. Full output is preserved in `candidate_parse.log`.

This is a **test-entry precondition failure**, not a failed gameplay assertion. `project.godot:26` declares `NightProfile` as an autoload. The frozen mini runner documents at lines 28–30 and 58–60 that it defers loading tests until the scene tree registers project autoloads. The direct check-only entry does not provide the context this test suite expects. The error does not prove the suite will otherwise parse or pass; only a properly initialized execution can establish that.

The run stopped at that first failure. Both scene inspections and all eight tests were **not executed (0/8)**. No candidate assertion, test implementation, production file or execution command was changed and no retry was performed. All 1276 original input files still matched after import; only generated engine cache and a Python `release_gate` bytecode cache appeared. Godot processes were confirmed absent, and the exclusive window was explicitly released.

A subsequent attempt must preserve this failure and separately revise the execution protocol to load the unchanged candidate after project autoload initialization (as the existing mini runner does). It must still inspect the two inherited scene trees and retain every behavioral failure. This archive does not claim those checks passed and does not authorize another execution.

`execution_state.json` contains the original running/stopped state and successful import result; `execution_plan.json` is the original unmodified plan. `input_manifest.json` pins all inputs. `summary.json` distinguishes the import pass, parse failure and unexecuted steps. The local `.gitattributes` preserves raw evidence bytes in Git.
