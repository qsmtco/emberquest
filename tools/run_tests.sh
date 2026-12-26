#!/usr/bin/env bash
# EmberQuest test gate: gdUnit4 suites + quest validator, all headless.
# Usage: tools/run_tests.sh   (GODOT=/path/to/godot to override the engine)
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

echo "== import =="
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

echo "== gdUnit4 =="
"$GODOT" --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests -c --ignoreHeadlessMode
rc_gd=$?
echo "gdUnit4 exit code: $rc_gd"

echo "== quest validator =="
"$GODOT" --headless --path . --script res://tools/validate_quests.gd
rc_v=$?
echo "validator exit code: $rc_v"

echo "== ai art pipeline selftest =="
python3 tools/ai_art.py selftest
rc_a=$?
echo "ai_art exit code: $rc_a"

if [ "$rc_gd" -ne 0 ] || [ "$rc_v" -ne 0 ] || [ "$rc_a" -ne 0 ]; then
	echo "FAIL (gdUnit4=$rc_gd validator=$rc_v ai_art=$rc_a)"
	exit 1
fi
echo "ALL GREEN (gdUnit4 + validator + ai_art)"
