#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

if nvidia-smi >/dev/null 2>&1; then
	export __NV_PRIME_RENDER_OFFLOAD=1 __VK_LAYER_NV_optimus=NVIDIA_only
fi

if [ -e build_out/partial-pressure.x86_64 ]; then
	exec build_out/partial-pressure.x86_64 "$@"
fi
exec godot --path . "$@"
