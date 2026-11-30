read_liberty $::env(LIBERTY)
read_verilog $::env(NETLIST)
link_design core_top
read_sdc $::env(SDC)
report_checks -path_delay max -group_path_count 3 -fields {slew cap fanout}
report_wns
report_tns
report_power
