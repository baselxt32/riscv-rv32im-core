#!/usr/bin/env bash
set -euo pipefail

root=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
cd "$root"
if [ -f "$HOME/oss-cad-suite/environment" ]; then
    source "$HOME/oss-cad-suite/environment" >/dev/null
fi
lib=$(find asic/pdk -path '*/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib' -print -quit)
if [ -z "$lib" ]; then
    echo 'Sky130 HD typical Liberty file is missing under asic/pdk' >&2
    exit 1
fi
lib="$root/$lib"
mkdir -p asic/results
cat > asic/results/synth.ys <<EOF
read_liberty -lib "$lib"
read_verilog -sv -DASIC_SYNTH -DSYNTHESIS rtl/alu.sv rtl/control.sv rtl/csr_file.sv rtl/forwarding_unit.sv rtl/hazard_unit.sv rtl/imm_gen.sv rtl/muldiv.sv rtl/pipeline_core.sv rtl/regfile.sv rtl/uart_tx.sv asic/core_top.sv
hierarchy -check -top core_top
synth -top core_top -noabc
dfflibmap -liberty "$lib"
abc -liberty "$lib" -script "+strash; map"
clean
stat -liberty "$lib"
flatten
clean
stat -liberty "$lib"
write_verilog -noattr -noexpr -nodec asic/results/core_top_mapped.v
write_json asic/results/core_top_mapped.json
EOF
yosys -Q -T -l asic/results/synth.log -s asic/results/synth.ys > asic/results/synth.stdout 2>&1
tail -n 20 asic/results/synth.log
