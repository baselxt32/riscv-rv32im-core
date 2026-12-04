# OpenLane physical-design results

The `baseline_50` run completed OpenLane 2.3.10 from RTL through GDS on sky130A with `sky130_fd_sc_hd` cells. The PDK version is `0fe599b2afb6708d281543108caf8310912f54af`. The 50 ns constraint passes setup and hold timing at nominal tt, ss, and ff corners. This layout is **not signed off**: antenna, maximum slew, and maximum capacitance checks still report violations.

The die is 1100 × 1100 µm and the core rectangle is 900 × 900 µm. The area leaves space for clock cells, hold repair, diodes, and routing around the register file and pipeline logic. The effective placed core area reported by OpenLane is 807212 µm².

## Baseline at 50 ns

| Metric | Reported value |
| --- | ---: |
| Standard-cell instances | 44377 |
| Sequential-cell instances | 2205 |
| Standard-cell area | 326911 µm² |
| Utilization | 0.404988 |
| Magic DRC violations | 0 |
| KLayout DRC violations | 0 |
| Netgen LVS errors | 0 |
| Antenna violating nets / pins | 62 / 91 |
| Maximum slew violations | 5105 |
| Maximum capacitance violations | 143 |
| Maximum fanout violations | 0 |

The Netgen report says `Circuits match uniquely`. The detailed router reached zero route DRC errors after seven iterations. The antenna and electrical violations are separate from the geometric DRC counts. OpenLane inserted 454 antenna cells, but 62 violating nets remain.

| Nominal corner | Setup path slack | Setup WNS | Setup TNS | Hold path slack | Hold WNS | Hold TNS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| tt, 25 °C, 1.80 V | 33.345139149251615 ns | 0 ns | 0 ns | 0.39891702181777045 ns | 0 ns | 0 ns |
| ss, 100 °C, 1.60 V | 17.580970066276986 ns | 0 ns | 0 ns | 1.4530208558731743 ns | 0 ns | 0 ns |
| ff, −40 °C, 1.95 V | 39.374328911796 ns | 0 ns | 0 ns | 0.08875744834770499 ns | 0 ns | 0 ns |

At maximum interconnect parasitics, the tt, ss, and ff setup path slacks are 32.8695124866232 ns, 16.78047615024382 ns, and 39.04919875757158 ns. Their hold path slacks are 0.32967685070575214 ns, 1.359761008944068 ns, and 0.03615008394951638 ns. WNS and TNS are zero in all three maximum-parasitic reports. The 50 ns period corresponds to 20 MHz.

I then reran OpenSTA on this same routed netlist and extracted maximum-parasitic SPEF, changing only the clock period in the SDC. This is a fixed-layout timing sweep; placement and routing were not repeated for each period. The best passing whole-nanosecond periods tested were:

| Corner | Passing period | Setup WNS / TNS | Failing period | Setup WNS / TNS | Fmax at passing period |
| --- | ---: | ---: | ---: | ---: | ---: |
| tt | 18 ns | 0 / 0 ns | 17 ns | −0.13 / −0.20 ns | 1000/18 MHz |
| ss | 34 ns | 0 / 0 ns | 33 ns | −0.22 / −0.22 ns | 1000/34 MHz |
| ff | 11 ns | 0 / 0 ns | 10 ns | −0.95 / −11.63 ns | 1000/11 MHz |

The full OpenSTA logs are in `results/sta_baseline_<corner>_<period>.log`. The reusable command is `bash asic/run_postroute_sta.sh baseline_50 ss 34`.

The maximum-parasitic ss critical path starts at the `cpu.exmem_mem_read` flop and ends at `cpu.m_result[15]`. It goes through high-fanout control logic, a long buffer chain, and XOR/XNOR arithmetic logic. The pre-layout Yosys/OpenSTA path was through decode and ID/EX write-enable gating; physical optimization changed which path is worst. The full path is in `runs/baseline_50/54-openroad-stapostpnr/max_ss_100C_1v60/max.rpt`.

OpenLane reported `power__total = 0.035211771726608276 W`. This is a vectorless estimate without program activity. It is not measured workload power.

The post-route gate netlist passes 49 official ISA tests, with one listed test skipped, and passes matrix multiply, strided sum, and linked-list walk workloads. These tests use the external simulation memories. The instruction and data memory arrays were excluded from synthesis; the top exposes instruction and data memory ports. The register file is built from flip-flops, not a memory macro.

The previous synthesis-only run used a different PDK version and ideal clocks, so its cell area and period are not a controlled before/after comparison with this physical run.

## Repair experiment at 50 ns

The `repair_50` run uses the same RTL, PDK, die, and SDC. It enables heuristic diode insertion at a 50 µm threshold, ten global-route antenna repair iterations, post-global-route design repair, and wire-length repair. The high diode count makes this a poor final configuration. The repaired netlist still passes all 49 official ISA tests and the same three C-model workloads.

| Metric | Baseline | Repair |
| --- | ---: | ---: |
| Standard-cell instances | 44377 | 88180 |
| Sequential-cell instances | 2205 | 2205 |
| Antenna cells | 454 | 42036 |
| Cell area | 326911 µm² | 439947 µm² |
| Utilization | 0.404988 | 0.545021 |
| Antenna violating nets / pins | 62 / 91 | 11 / 11 |
| Maximum slew violations | 5105 | 517 |
| Maximum capacitance violations | 143 | 19 |
| Maximum fanout violations | 0 | 0 |
| Magic DRC / KLayout DRC violations | 0 / 0 | 0 / 0 |
| Netgen LVS errors | 0 | 0 |
| Vectorless power estimate | 0.035211771726608276 W | 0.03720632940530777 W |

At maximum-parasitic ss and a 50 ns constraint, the setup path slack fell from 16.78047615024382 ns to 12.405863354412398 ns. The critical path still launches at `cpu.exmem_mem_read` and ends at `cpu.m_result[15]`; this repair did not fix it. At maximum-parasitic ff, the repair run has hold WNS −0.08529421854674245 ns and hold TNS −0.8884784270892649 ns. The baseline had zero hold WNS/TNS. The repair therefore made timing worse as well as growing the design.

The same fixed-layout OpenSTA sweep on `repair_50` gives tt setup pass at 20 ns and fail at 19 ns (WNS −0.55 ns, TNS −1.84 ns), ss pass at 38 ns and fail at 37 ns (WNS −0.59 ns, TNS −0.89 ns), and ff setup pass at 13 ns and fail at 12 ns (WNS −0.51 ns, TNS −2.62 ns). The ff hold violation remains at these setup-passing periods. The passing-period Fmax values are 1000/20 MHz, 1000/38 MHz, and 1000/13 MHz respectively. These are timing checks on each fixed routed layout, not separate place-and-route runs at every period.

The GDS and screenshots are `runs/baseline_50/final/gds/core_top.gds`, `layout_baseline.png`, `runs/repair_50/final/gds/core_top.gds`, and `layout_repair.png`. The raw metric snapshots are `results/baseline_metrics.json` and `results/repair_metrics.json`. Both GDS files are local and ignored by Git because of their size. Neither GDS is signed off: the baseline has antenna and electrical violations, and the repair has antenna, electrical, and ff hold violations.

## RTL timing path and fault overlap

The baseline and repair GDS files use the original RTL. The path report led to a one-line change in `pipeline_core.sv`: the multiply start condition now uses latched `fault_q` instead of the combinational `fault` signal. A directed overlap test then exposed an existing bug: when a load faulted in MEM on the same cycle as an older `lui` reached WB, the older instruction did not retire. The fault path now lets the older WB instruction commit on that cycle, then latches the fault to stop younger instructions. The new `fault_m_tb` checks that the older `lui` retires and the younger multiply does not.

The `rtl_fix_50` run includes the fault-overlap fix and the changed multiply start gate, but still has a one-cycle MUL. It completed with 40763 cells, 2205 sequential cells, 288329 µm² area, and 0.357191 utilization. At maximum-parasitic ss its 50 ns setup path slack is 18.719252455730132 ns, compared with 16.78047615024382 ns for the baseline. The path now starts at `cpu.exmem_rd[0]` and ends at `cpu.m_result[31]`, running through forwarding selection and the combinational multiplier. This is a same-PDK, same-constraint comparison, unlike the older synthesis-only run.

The intermediate layout has zero Magic and KLayout DRC violations and a clean Netgen LVS match. It still has 46 antenna-violating nets, 4546 maximum slew violations, 108 maximum capacitance violations, and maximum-parasitic ff hold WNS −0.010355050443539663 ns. Its vectorless power estimate is 0.02201724611222744 W. It is not signed off. On the fixed routed layout, maximum-parasitic setup passes at 16 ns tt, 32 ns ss, and 11 ns ff; it fails at 15 ns tt (WNS −0.95 ns, TNS −2.83 ns), 31 ns ss (WNS −0.28 ns, TNS −0.28 ns), and 10 ns ff (WNS −0.08 ns, TNS −0.08 ns). The ff hold failure remains at the setup-passing period.

The multiplier now captures its operands and finishes MUL on the next cycle. The two-cycle implementation passes 8512 directed random/edge operations under Icarus and Verilator. Both full simulation runs pass 14 directed testbenches, 24 C-model programs with 6582 retirements, and 49 official ISA tests with one skipped. The formal suite reports 46 pass, 0 fail, 0 error, and 0 timeout; the M checks use ALTOPS and do not prove the real multiplier arithmetic. The C-model regression took 9856 cycles with one-cycle MUL and 9941 cycles with two-cycle MUL for the same 6582 retirements.

## Two-cycle MUL layout

The `mul_pipe_50` run completed RTL through GDS using the final two-cycle MUL RTL and the baseline physical config. Its routed netlist passes 49 official ISA tests, one skipped, and the matrix, stride, and linked-list gate-level programs. Magic DRC, KLayout DRC, and Netgen LVS pass. It is **not signed off**: antenna, maximum slew, and maximum capacitance checks fail.

| Metric | Original baseline | Fault/start fix | Two-cycle MUL |
| --- | ---: | ---: | ---: |
| Standard-cell instances | 44377 | 40763 | 44912 |
| Sequential-cell instances | 2205 | 2205 | 2272 |
| Cell area | 326911 µm² | 288329 µm² | 326267 µm² |
| Utilization | 0.404988 | 0.357191 | 0.40419 |
| Best passing whole-ns ss setup period on fixed layout | 34 ns | 32 ns | 28 ns |
| Fmax from that period | 1000/34 MHz | 1000/32 MHz | 1000/28 MHz |
| Maximum-parasitic ss setup path slack at 50 ns | 16.78047615024382 ns | 18.719252455730132 ns | 22.14854140560234 ns |
| Maximum-parasitic ff hold path slack at 50 ns | 0.03615008394951638 ns | −0.010355050443539663 ns | 0.0501464439722049 ns |
| Antenna violating nets / pins | 62 / 91 | 46 / 49 | 43 / 51 |
| Maximum slew violations | 5105 | 4546 | 3298 |
| Maximum capacitance violations | 143 | 108 | 69 |
| Magic DRC / KLayout DRC / Netgen LVS errors | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| Vectorless power estimate | 0.035211771726608276 W | 0.02201724611222744 W | 0.005822606850415468 W |

The final netlist has 1024 `sky130_fd_sc_hd__dfxtp_1` cells whose Q pins are named `cpu.rf.regs`. At 20.019200000 µm² per cell in the tt Liberty file, these register-file storage flops total 20499.660800000 µm², or 20499.660800000/326267 of the total reported cell area. This is a lower bound for the full register file: its read muxes and write logic are additional cells and are not isolated by the flattened post-route area report. No SRAM macro is used.

At 50 ns and maximum parasitics, tt/ss/ff setup WNS and TNS are all zero. Their setup path slacks are 36.77361452766837 ns, 22.14854140560234 ns, and 41.69964402918155 ns. Hold WNS and TNS are zero at all three corners; hold path slacks are 0.3162104001477041 ns, 1.3724108904444101 ns, and 0.0501464439722049 ns. The new worst slow-corner path launches at `cpu.m_unit.remainder[3]` and ends at `cpu.m_result[30]` through the divider's next-result logic. The one-cycle multiply path is no longer worst.

The fixed-layout, maximum-parasitic setup sweep passes at 14 ns tt, 28 ns ss, and 9 ns ff. It fails at 13 ns tt (WNS −0.23 ns, TNS −0.40 ns), 27 ns ss (WNS −0.85 ns, TNS −1.96 ns), and 8 ns ff (WNS −0.30 ns, TNS −0.73 ns). These passing periods correspond to 1000/14 MHz, 1000/28 MHz, and 1000/9 MHz. The sweep changes the SDC on the same routed GDS; it does not place and route each period again.

The vectorless power values above use no program switching trace, so they are estimates and cannot establish workload power savings. The GDS is `runs/mul_pipe_50/final/gds/core_top.gds`; a compressed copy is `core_top_mul_pipe.gds.gz`. Its KLayout image is `layout_mul_pipe.png`, and the metric snapshot is `results/mul_pipe_metrics.json`. This GDS is not signed off.

## Targeted physical repair

The `targeted_50` run keeps the two-cycle MUL RTL and enables diode insertion on input ports, an 85 µm heuristic diode threshold, ten global-route antenna repair iterations, and post-global-route electrical repair. It is a completed RTL-to-GDS run, but it is **not signed off**. It reduced antenna-violating nets from 43 to 2. The two remaining nets are `imem_rdata[21]` and `_22987_`. It also increased antenna cells to 28269, total standard-cell instances to 72802, cell area to 395279 µm², and utilization to 0.489685. Maximum slew violations increased to 14641 and maximum capacitance violations increased to 151; maximum fanout violations remain zero. Magic DRC and KLayout DRC report zero errors, and Netgen LVS reports a unique match.

At maximum parasitics and 50 ns, tt/ss/ff setup WNS and TNS are zero with path slacks of 36.027313707624316 ns, 21.84183029596659 ns, and 41.03485312137547 ns. Hold WNS and TNS are zero with path slacks of 0.26488123555391635 ns, 1.2752710359791095 ns, and 0.011740164728235714 ns. The fixed-layout setup sweep passes at 14 ns tt, 29 ns ss, and 9 ns ff; it fails at 13 ns tt (WNS −0.97 ns, TNS −76.32 ns), 28 ns ss (WNS −0.16 ns, TNS −0.25 ns), and 8 ns ff (WNS −0.97 ns, TNS −122.91 ns). Its vectorless power estimate is 0.005987310782074928 W. The metric snapshot is `results/targeted_metrics.json`.

This variant is worse than `mul_pipe_50` for area, slow-corner setup period, slew, and capacitance. The remaining antenna and electrical violations prevent either GDS from being called signed off. The useful result is the smaller `mul_pipe_50` layout plus the measured failed repair tradeoffs.

## Electrical repair experiment

The `electrical_50` run uses the two-cycle MUL RTL with input-port diodes, twenty global-route antenna repair iterations, post-global-route design repair, and tighter slew and capacitance margins. It completed GDS, Magic DRC, KLayout DRC, and Netgen LVS. Both DRC tools report zero violations and LVS reports zero errors. The final layout has 46316 standard-cell instances, 2272 sequential cells, 330034 µm² cell area, and 0.408857 utilization. The vectorless power estimate is 0.005849245470017195 W.

At 50 ns and maximum parasitics, tt/ss/ff setup path slacks are 35.297056943007476, 21.590276844111028, and 40.53878769637487 ns. Hold path slacks are 0.29141601068212214, 1.3290364740470373, and 0.03514000301314538 ns. Setup and hold WNS/TNS are zero at all three corners. A fixed-layout, whole-ns setup sweep passes at 15 ns tt, 29 ns ss, and 10 ns ff, and fails at 14 ns tt, 28 ns ss, and 9 ns ff. The corresponding Fmax values are 1000/15, 1000/29, and 1000/10 MHz.

The remaining electrical errors are 7 maximum slew checks and 2 maximum capacitance checks at the maximum-parasitic ss corner. They originate from two output pins, `_26562_/Y` and `_44508_/Y`, in `runs/electrical_50/55-openroad-stapostpnr/max_ss_100C_1v60/checks.rpt`. There are also 32 antenna-violating nets and 36 pins after detailed routing. Maximum fanout violations are zero. Its routed gate netlist passes 49 official ISA tests, with 0 failures and 1 listed skip, plus matrix multiply, strided sum, and linked-list walk. The metric snapshot is `results/electrical_metrics.json`. This GDS is **not signed off**. The smaller `mul_pipe_50` still has the best measured slow-corner timing and area among the final-RTL layouts reported above.

## Moderate diode experiment

The `balanced_diode_50` run adds `RUN_HEURISTIC_DIODE_INSERTION` with a 250 µm threshold to the electrical repair settings. OpenLane inserted 655 heuristic diodes. The completed GDS has 46971 standard-cell instances, including 2272 sequential cells and 1095 antenna cells, with 331673 µm² cell area and 0.410887 utilization. Magic and KLayout DRC report zero violations; Netgen LVS reports zero errors. Maximum-parasitic 50 ns setup and hold WNS/TNS are zero at tt, ss, and ff. Slow-corner setup path slack is 21.51855110562118 ns, and fast-corner hold path slack is 0.022345348426297675 ns. The vectorless power estimate is 0.005858536809682846 W.

The routed layout still has 30 antenna-violating nets and 30 pins, 127 maximum slew violations, and 3 maximum capacitance violations. Maximum fanout violations are zero. It is **not signed off**. This setting removes only two more antenna-violating nets than `electrical_50` while making electrical checks worse and increasing cell area. The raw metric snapshot is `results/balanced_metrics.json`. The earlier `balanced_50` run was interrupted before completion because its threshold was set without enabling heuristic insertion; it is not included in the comparison.
