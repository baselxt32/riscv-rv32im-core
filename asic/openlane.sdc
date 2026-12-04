create_clock -name core_clk -period $::env(CLOCK_PERIOD) [get_ports clk]
set_clock_uncertainty 0.5 [get_clocks core_clk]
set data_inputs [get_ports {rst imem_rdata* dmem_rdata* dmem_access_fault dmem_misaligned}]
set_input_delay -clock core_clk -max 2.0 $data_inputs
set_input_delay -clock core_clk -min 0.0 $data_inputs
set_output_delay -clock core_clk -max 2.0 [all_outputs]
set_output_delay -clock core_clk -min 0.0 [all_outputs]
set_load 0.02 [all_outputs]
if {[info exists ::env(OPENLANE_SDC_IDEAL_CLOCKS)] && $::env(OPENLANE_SDC_IDEAL_CLOCKS)} {
    unset_propagated_clock [all_clocks]
} else {
    set_propagated_clock [all_clocks]
}
