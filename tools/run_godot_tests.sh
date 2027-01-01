#!/usr/bin/env bash
# 用 Godot 无界面模式跑规则核心的单元测试和种子回放测试。
#
# Godot 在无界面模式下出错时有时仍然返回“成功”，所以这里不只看退出码，还会：
#   - 要求日志里出现 YY_TESTS_RESULT 结果行，且 failed=0；
#   - 日志里出现脚本错误 / 解析错误就判失败。
# 用法：bash tools/run_godot_tests.sh   （可用环境变量 GODOT 指定 Godot 程序位置）
set -uo pipefail

GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
LOG="$(mktemp)"

echo "== Godot 版本 =="
"$GODOT" --version || { echo "✗ 找不到 Godot（$GODOT）"; exit 1; }

echo "== 导入项目 =="
# 刚克隆下来时没有导入缓存，引擎会先读主题、后导入主题里的字体，第一遍必然报“字体不存在”。
# 所以第一遍只建缓存，第二遍再查错：真正坏掉的资源和脚本，第二遍和测试里照样会报。
timeout 300 "$GODOT" --headless --path . --import 2>&1 | tail -n 3
timeout 300 "$GODOT" --headless --path . --import 2>&1 | tee "$LOG"

echo "== 运行测试 =="
timeout 300 "$GODOT" --headless --path . --script res://tests/run_tests.gd 2>&1 | tee -a "$LOG"
status=${PIPESTATUS[0]}

fail=0
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script|Compile Error" "$LOG"; then
  echo "✗ 日志里出现脚本错误"
  fail=1
fi
result_line="$(grep -E "^YY_TESTS_RESULT " "$LOG" | tail -n 1)"
if [ -z "$result_line" ]; then
  echo "✗ 测试没有输出结果行，可能根本没跑起来"
  fail=1
elif ! grep -q " failed=0$" <<<"$result_line"; then
  echo "✗ 有测试失败：$result_line"
  fail=1
fi
if [ "$status" -ne 0 ]; then
  echo "✗ Godot 退出码为 $status"
  fail=1
fi

rm -f "$LOG"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
echo "✓ Godot 测试通过：$result_line"
