module sva_top(input logic clk);
    logic rst = 1'b1;
    always_ff @(posedge clk) rst <= 1'b0;

    (* anyseq *) logic [31:0] instr;
    (* anyseq *) logic [31:0] load_data;

    pipeline_core #(.IMEM_WORDS(16), .DMEM_BYTES(64)) core (
        .clk(clk), .rst(rst),
        .imem_rdata(instr), .dmem_rdata(load_data),
        .dmem_access_fault(1'b0), .dmem_misaligned(1'b0)
    );
endmodule
