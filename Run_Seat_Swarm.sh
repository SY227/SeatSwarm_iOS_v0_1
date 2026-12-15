#!/bin/bash
# Optional override: SIMULATOR_DEVICE="iPhone 18 Pro" bash Run_Seat_Swarm.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd -P)"
source "$ROOT/ci/xcode-common.sh"
seat_setup run
seat_install Debug
seat_launch "$@"
echo "Preference Seat Swarm launched. Drag one passenger onto another seat."
