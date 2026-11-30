module core_top (
    input  logic        clk,
    input  logic        rst,
    output logic [31:0] imem_addr,
    input  logic [31:0] imem_rdata,
    output logic        dmem_read_en,
    output logic        dmem_write_en,
    output logic [2:0]  dmem_funct3,
    output logic [31:0] dmem_addr,
    output logic [31:0] dmem_wdata,
    input  logic [31:0] dmem_rdata,
    input  logic        dmem_access_fault,
    input  logic        dmem_misaligned,
    output logic        uart_tx_pin,
    output logic        fault
);
    pipeline_core cpu (
        .clk(clk), .rst(rst),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_read_en(dmem_read_en), .dmem_write_en(dmem_write_en),
        .dmem_funct3(dmem_funct3), .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata), .dmem_rdata(dmem_rdata),
        .dmem_access_fault(dmem_access_fault),
        .dmem_misaligned(dmem_misaligned),
        .uart_tx_pin(uart_tx_pin), .fault(fault)
    );
endmodule
