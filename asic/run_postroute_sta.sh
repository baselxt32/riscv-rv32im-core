#!/usr/bin/env bash
set -euo pipefail

root=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
tag=${1:-baseline_50}
corner=${2:-ss}
period=${3:-50}
case "$corner" in
    tt) liberty=sky130_fd_sc_hd__tt_025C_1v80.lib ;;
    ss) liberty=sky130_fd_sc_hd__ss_100C_1v60.lib ;;
    ff) liberty=sky130_fd_sc_hd__ff_n40C_1v95.lib ;;
    *) echo 'corner must be tt, ss, or ff' >&2; exit 2 ;;
esac
if [[ ! "$period" =~ ^[0-9]+$ ]]; then
    echo 'period must be a whole number of nanoseconds' >&2
    exit 2
fi
if ! command -v sta >/dev/null 2>&1; then
    if [[ -x "$root/asic/tools/OpenSTA/build/sta" ]]; then
        export PATH="$root/asic/tools/OpenSTA/build:$PATH"
    else
        echo 'OpenSTA is missing' >&2
        exit 1
    fi
fi
pdk="$root/asic/pdk/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A"
export ASIC_LIB="$pdk/libs.ref/sky130_fd_sc_hd/lib/$liberty"
export ASIC_NETLIST="$root/asic/runs/$tag/final/nl/core_top.nl.v"
export ASIC_SPEF="$root/asic/runs/$tag/final/spef/max/core_top.max.spef"
export ASIC_SDC="$root/asic/openlane.sdc"
export CLOCK_PERIOD="$period"
exec sta -exit "$root/asic/sta_postroute.tcl"
