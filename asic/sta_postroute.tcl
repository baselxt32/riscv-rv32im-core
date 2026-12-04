read_liberty $::env(ASIC_LIB)
read_verilog $::env(ASIC_NETLIST)
link_design core_top
source $::env(ASIC_SDC)
read_spef $::env(ASIC_SPEF)
report_wns
report_tns
report_checks -path_delay max -group_count 1
