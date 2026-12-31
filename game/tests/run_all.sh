#!/usr/bin/env bash
# Запускает тесты по десять сразу (или по JOBS), долгие первыми, каждый со своей временной папкой сохранений.
# Без имён запускает все: bash tests/run_all.sh [test_balance ...]
set -u
cd "$(dirname "$0")/.."
godot="${GODOT:-/c/Tools/Godot/Godot_v4.8-stable_win64_console.exe}"
work="$(mktemp -d)"
one() {
	local home="$work/oborbot-verify-scene-$1"
	mkdir -p "$home"
	APPDATA="$(cygpath -w "$home")" timeout 400 "$godot" --headless --path . --script "res://tests/$1.gd" >"$work/$1.log" 2>&1
	echo "$1 exit=$?" | tee -a "$work/summary.txt"
}
if [ $# -eq 0 ]; then
	slow="test_stage1 test_wheelie test_ride_height test_fuel_stop test_works"
	set -- $slow $(ls tests/test_*.gd | xargs -n1 basename | sed 's/\.gd$//' | grep -vxF "$(printf '%s\n' $slow)")
fi
for name in "$@"; do
	one "$name" &
	while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-10}" ]; do wait -n; done
done
wait
failed="$(grep -vc 'exit=0$' "$work/summary.txt")"
echo "Failed: $failed, logs: $work"
[ "$failed" -eq 0 ]
