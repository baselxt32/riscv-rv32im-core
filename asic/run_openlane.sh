#!/usr/bin/env bash
set -euo pipefail

root=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
period=${1:-50}
tag=${2:-period_${period}}
variant=${3:-baseline}
if [[ ! "$period" =~ ^[0-9]+$ ]]; then
    echo 'clock period must be an integer number of nanoseconds' >&2
    exit 2
fi
if ! command -v openlane >/dev/null 2>&1; then
    echo 'OpenLane 2 is missing. Enter its Nix shell before running this script.' >&2
    exit 1
fi
configs=("$root/asic/openlane_config.json")
if [[ "$variant" == repair ]]; then
    configs+=("$root/asic/openlane_repair.json")
elif [[ "$variant" == targeted ]]; then
    configs+=("$root/asic/openlane_targeted.json")
elif [[ "$variant" == electrical ]]; then
    configs+=("$root/asic/openlane_electrical.json")
elif [[ "$variant" == balanced ]]; then
    configs+=("$root/asic/openlane_balanced.json")
elif [[ "$variant" != baseline ]]; then
    echo 'variant must be baseline, repair, targeted, electrical, or balanced' >&2
    exit 2
fi
openlane --pdk-root "$root/asic/pdk" \
    --run-tag "$tag" \
    --override-config "CLOCK_PERIOD=$period" \
    "${configs[@]}"
