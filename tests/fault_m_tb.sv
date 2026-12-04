module fault_m_tb;
    logic clk = 1'b0;
    logic rst = 1'b1;
    logic fault, rvfi_valid;
    logic [31:0] rvfi_pc_rdata;
    integer retired = 0;

    always #5 clk = ~clk;

    pipeline_core dut (
        .clk(clk), .rst(rst), .fault(fault),
        .rvfi_valid(rvfi_valid), .rvfi_pc_rdata(rvfi_pc_rdata)
    );

    initial begin
        #1;
        dut.imem0.words[0] = 32'h20000137;
        dut.imem0.words[1] = 32'h00012083;
        dut.imem0.words[2] = {7'b0000001, 5'd0, 5'd0, 3'b000, 5'd3, 7'b0110011};
        dut.imem0.words[3] = 32'h00100213;
        repeat (2) @(negedge clk);
        rst = 1'b0;
        repeat (12) @(negedge clk);
        if (!fault) $fatal(1, "missing memory fault");
        if (dut.rf.regs[2] !== 32'h20000000)
            $fatal(1, "older instruction did not write back");
        if (dut.rf.regs[3] !== 0 || dut.rf.regs[4] !== 0)
            $fatal(1, "younger instruction wrote a register");
        if (retired != 1) $fatal(1, "retired %0d instructions", retired);
        $display("PASS memory fault with younger multiply");
        $finish;
    end

    always @(posedge clk) begin
        if (!rst && rvfi_valid) begin
            if (rvfi_pc_rdata != 0) $fatal(1, "younger instruction retired");
            retired = retired + 1;
        end
    end
endmodule
