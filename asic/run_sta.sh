#!/usr/bin/env bash
set -euo pipefail

root=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
cd "$root"
corner=${1:-tt}
period=${2:-200}
case "$corner" in
    tt) name=sky130_fd_sc_hd__tt_025C_1v80.lib ;;
    ss) name=sky130_fd_sc_hd__ss_100C_1v60.lib ;;
    *) echo 'corner must be tt or ss' >&2; exit 2 ;;
esac
lib=$(find asic/pdk -path "*/sky130A/libs.ref/sky130_fd_sc_hd/lib/$name" -print -quit)
if [ -z "$lib" ]; then
    echo "missing $name under asic/pdk" >&2
    exit 1
fi
sta=asic/tools/OpenSTA/build/sta
if [ ! -x "$sta" ]; then
    sta=$(command -v sta || true)
fi
if [ -z "$sta" ]; then
    echo 'OpenSTA is required' >&2
    exit 1
fi
mkdir -p asic/results
LIBERTY="$root/$lib" NETLIST="$root/asic/results/core_top_mapped.v" \
    SDC="$root/asic/constraints.sdc" PERIOD_NS="$period" \
    "$sta" -no_splash -no_init -exit asic/sta.tcl \
    > "asic/results/sta_${corner}_${period}.log" 2>&1
tail -n 25 "asic/results/sta_${corner}_${period}.log"
