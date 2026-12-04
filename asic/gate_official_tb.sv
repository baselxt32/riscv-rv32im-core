module gate_official_tb;
    logic clk = 1'b0;
    logic rst = 1'b1;
    logic [31:0] imem_addr, imem_rdata, prog_instr;
    logic dmem_read_en, dmem_write_en;
    logic [2:0] dmem_funct3;
    logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    logic dmem_access_fault, dmem_misaligned;
    logic uart_tx_pin, fault;
    logic [31:0] tohost;
    string imem_file, dmem_file;
    integer cycles = 0;

    always #5 clk = ~clk;

    core_top dut (
        .clk(clk), .rst(rst),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_read_en(dmem_read_en), .dmem_write_en(dmem_write_en),
        .dmem_funct3(dmem_funct3), .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata), .dmem_rdata(dmem_rdata),
        .dmem_access_fault(dmem_access_fault), .dmem_misaligned(dmem_misaligned),
        .uart_tx_pin(uart_tx_pin), .fault(fault)
    );

    imem #(.WORDS(2048), .BASE_ADDR(32'h80000000)) instr_mem (
        .addr(imem_addr), .instr(prog_instr)
    );

    always_comb begin
        case (imem_addr)
            32'h00000000: imem_rdata = 32'h80000fb7;
            32'h00000004: imem_rdata = 32'h000f8067;
            default: imem_rdata = prog_instr;
        endcase
    end

    dmem #(.BYTES(16384), .BASE_ADDR(32'h80000000),
           .ALLOW_MISALIGNED(1'b1)) data_mem (
        .clk(clk), .rst(rst),
        .read_enable(dmem_read_en), .write_enable(dmem_write_en),
        .funct3(dmem_funct3), .addr(dmem_addr),
        .write_data(dmem_wdata), .read_data(dmem_rdata),
        .access_fault(dmem_access_fault), .misaligned(dmem_misaligned)
    );

    initial begin
        if (!$value$plusargs("imem=%s", imem_file) ||
            !$value$plusargs("dmem=%s", dmem_file) ||
            !$value$plusargs("tohost=%h", tohost))
            $fatal(1, "missing official-test arguments");
        repeat (2) @(negedge clk);
        rst = 1'b0;
        $readmemh(imem_file, instr_mem.words);
        $readmemh(dmem_file, data_mem.bytes);
        repeat (100000) @(posedge clk);
        $fatal(1, "gate test timeout after %0d cycles, pc=%08x", cycles, imem_addr);
    end

    always @(negedge clk) begin
        if (!rst) begin
            cycles = cycles + 1;
            if (fault)
                $fatal(1, "gate test core fault pc=%08x", imem_addr);
            if (dmem_write_en && dmem_addr == tohost && dmem_wdata != 0) begin
                if (dmem_wdata != 32'd1)
                    $fatal(1, "official test fail code=%0d", dmem_wdata);
                $display("OFFICIAL PASS cycles=%0d", cycles);
                $finish;
            end
        end
    end
endmodule
