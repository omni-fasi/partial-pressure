#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

godot --headless --path . --export-release "Linux" build_out/partial-pressure.x86_64

echo "Export results:"
ls -lh build_out
du -sh build_out
