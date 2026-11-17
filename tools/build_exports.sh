#!/usr/bin/env bash
set -euo pipefail

# 守夜灯火 / Lantern Keeper — 自动化检查、测试与多端打包脚本
GODOT_BIN="${GODOT_BIN:-/Users/huzz/Software/Godot_mono.app/Contents/MacOS/Godot}"

echo "==> [1/4] Running static lint..."
python3 .agents/skills/godot/scripts/debug/lint_project.py . --warnings-as-errors

echo "==> [2/4] Running headless scene & physics validation..."
python3 .agents/skills/godot/scripts/debug/validate_project.py . --warnings-as-errors

echo "==> [3/4] Running unit tests..."
python3 .agents/skills/godot/scripts/test/run_tests.py .

echo "==> [4/4] Preparing export directories..."
mkdir -p build/windows build/macos build/android build/taptap

if [[ "${1:-}" == "--export-pck" ]]; then
  echo "==> Exporting PCK packages for all 4 presets..."
  "$GODOT_BIN" --headless --path . --export-pack "Windows Desktop (Steam)" build/windows/LanternKeeper.pck
  "$GODOT_BIN" --headless --path . --export-pack "macOS (Steam)" build/macos/LanternKeeper.pck
  "$GODOT_BIN" --headless --path . --export-pack "Android (Overseas Ad+IAP)" build/android/LanternKeeper.pck
  "$GODOT_BIN" --headless --path . --export-pack "Android (TapTap CN Playtest)" build/taptap/LanternKeeper_TapTap.pck
  echo "==> All 4 PCK packages exported under build/."
else
  echo "All checks passed. Pass --export-pck to export .pck bundles or install Godot 4.7 export templates for full binary exports."
fi
