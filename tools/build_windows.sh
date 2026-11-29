#!/usr/bin/env bash
# Сборка под Windows: экспорт из Godot, наша иконка в exe, архив для скачивания.
#   GODOT=/путь/к/godot tools/build_windows.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
mkdir -p "$ROOT/build" "$ROOT/builds"
rm -f "$ROOT/build/Unpack.exe"
"$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT/game" --export-release "Windows Desktop" "$ROOT/build/Unpack.exe" >/dev/null 2>&1 || true
test -f "$ROOT/build/Unpack.exe"
python3 "$ROOT/tools/set_exe_icon.py" "$ROOT/build/Unpack.exe"
rm -f "$ROOT/builds/Unpack-win64.zip"
(cd "$ROOT/build" && zip -q -9 "$ROOT/builds/Unpack-win64.zip" Unpack.exe)
ls -la "$ROOT/builds/Unpack-win64.zip"
