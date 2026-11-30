# Sky130 synthesis and timing

This is a synthesis-only ASIC run of the RV32IM pipeline. I used Yosys to map the core to `sky130_fd_sc_hd` cells and OpenSTA to check setup timing. OpenLane, placement, clock-tree synthesis, routing, and signoff were not run: this Mac has neither Nix nor Docker. The numbers below are for a mapped netlist with ideal clock and no routed wire parasitics. They are not a tapeout result.

## What was synthesized

`core_top.sv` wraps the pipeline, register file, ALU, multiplier/divider, CSRs, and UART transmitter. `ASIC_SYNTH` exposes instruction and data memory as ports. The behavioral `imem.sv` and `dmem.sv` arrays are excluded, so they do not become flip-flops. The memory interface expects a combinational instruction read, a combinational data read, and a clocked store. The external memory system must implement the byte enables, alignment checks, and access faults that `dmem.sv` provides in simulation. The UART remains inside the top.

The register file maps to 1,024 `sky130_fd_sc_hd__edfxtp_1` flip-flops. It is not an SRAM macro. In the final flattened netlist, the cells originating from `cpu.rf` occupy 53,313.632000 µm² of the 256,727.472000 µm² total. The register-file flops account for 30,749.491200 µm² of that area. This count includes its read muxes and write/reset logic. I selected the `cpu.rf` cells in the mapped Yosys JSON netlist and ran `stat -liberty` on that selection.

## Reproduce

The run used OSS CAD Suite Yosys `0.71+77`, OpenSTA source commit `39f9dec68a07d658b38d7d99a493479e077c1c30`, and the Sky130 PDK version `c6d73a35f524070e85faff4a6a9eef49553ebc2b`. Install OSS CAD Suite at `~/oss-cad-suite`, build OpenSTA as `asic/tools/OpenSTA/build/sta` or put `sta` on `PATH`, then install that PDK under `asic/pdk`. For example, with `volare` installed:

```sh
volare enable --pdk sky130 --pdk-root asic/pdk/volare c6d73a35f524070e85faff4a6a9eef49553ebc2b
bash asic/run_synth.sh
python3 asic/run_sweep.py
```

Run these from the repository root. `run_synth.sh` sources `~/oss-cad-suite/environment` when present. The scripts find the Liberty files under `asic/pdk`, write a mapped Verilog netlist and logs under `asic/results`, and save the full sweep to [timing.csv](results/timing.csv). `bash asic/run_sta.sh tt 49` and `bash asic/run_sta.sh ss 96` rerun individual timing points. The SDC sets one clock, 0.5 ns uncertainty, 2.0 ns maximum input and output delays, and 0.02 pF output load. The minimum input and output delays are 0.0 ns. Timing has no extracted wires or clock tree.

## Results

The final flattened netlist has 41,611 physical standard-cell instances, including 2,326 flip-flops. Yosys reports 256,727.472000 µm² of total cell area and 61,859.328000 µm² of sequential-cell area. This is cell area, not placed core area. The physical cell count excludes ten Yosys `$scopeinfo` records. The Liberty files are `sky130_fd_sc_hd__tt_025C_1v80.lib` and `sky130_fd_sc_hd__ss_100C_1v60.lib`.

| Corner | Fastest tested whole-ns period with WNS ≥ 0 | Fmax from that period | WNS | TNS | Critical path slack |
| --- | ---: | ---: | ---: | ---: | ---: |
| Typical, 25 °C, 1.80 V | 49 ns | 1000/49 MHz | 0.00 ns | 0.00 ns | 0.16 ns |
| Slow, 100 °C, 1.60 V | 96 ns | 1000/96 MHz | 0.00 ns | 0.00 ns | 0.81 ns |

At 48 ns, the typical corner fails with WNS −0.84 ns and TNS −273.01 ns. At 95 ns, the slow corner fails with WNS −0.19 ns and TNS −61.57 ns. The sweep uses integer-nanosecond steps; it does not claim a sub-nanosecond optimum. `report_wns` reports zero when all paths meet timing, while `report_checks` gives the positive path slack shown above.

The worst path starts at the flop for `ifid_instr[20]` (also named `cpu.csrs.addr[0]` in the flattened netlist), traverses instruction decode and ID/EX enable gating, and ends at the enable pin of the `idex_reg_write` flop. In the typical-corner report, the launch net has fanout 564 and the last NOR gate has fanout 325. The last gate contributes 30.68 ns of the 46.52 ns data arrival time. The path is control fanout, not the multiplier or divider. The mapped instance names are `_41866_` to `_41313_`; the full path is in `results/sta_tt_49.log` after rerunning the flow.

OpenSTA printed a power estimate but also warned that register activity propagation did not converge after 50 passes. No switching trace was supplied. I do not treat that estimate as a usable power result.

There is no placed core area, utilization, post-route WNS/TNS, DRC, LVS, or layout image from this flow.

## What limits frequency

1. The worst control net drives hundreds of loads without placement-aware buffering. Placement and routing may change this path substantially.
2. The 32×32 register file uses flops and muxes. An SRAM macro or a different register-file implementation would change area and timing, but would require a compatible memory macro and interface.
3. The decoder controls several wide pipeline enables. Registering or splitting decode control, and reducing shared fanout, are the first microarchitecture changes I would measure. I have not tried them in this run.

The ordinary simulation configuration does not define `ASIC_SYNTH`. Check it with `./run_tests.sh --simulator icarus` and `./run_tests.sh --simulator verilator`.
