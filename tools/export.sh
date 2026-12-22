#!/usr/bin/env bash
# Exports the Linux and the Windows build into build_out/. Needs Godot's export templates for both.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
G=tools/.bin/ppgodot; [ -x "$G" ] || G=godot
mkdir -p build_out/windows
nice -n 19 "$G" --headless --path . --export-release "Linux" build_out/partial-pressure.x86_64
nice -n 19 "$G" --headless --path . --export-release "Windows Desktop" build_out/windows/PartialPressure.exe
ls -lh build_out build_out/windows
