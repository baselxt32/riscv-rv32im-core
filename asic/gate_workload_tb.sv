module gate_workload_tb;
    logic clk = 1'b0;
    logic rst = 1'b1;
    logic [31:0] imem_addr, imem_rdata;
    logic dmem_read_en, dmem_write_en;
    logic [2:0] dmem_funct3;
    logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    logic dmem_access_fault, dmem_misaligned;
    logic uart_tx_pin, fault;
    string program_file, case_name;
    integer cycles = 0;
    integer expected, actual;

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

    imem #(.WORDS(4096)) instr_mem (
        .addr(imem_addr), .instr(imem_rdata)
    );

    dmem #(.BYTES(16384)) data_mem (
        .clk(clk), .rst(rst),
        .read_enable(dmem_read_en), .write_enable(dmem_write_en),
        .funct3(dmem_funct3), .addr(dmem_addr),
        .write_data(dmem_wdata), .read_data(dmem_rdata),
        .access_fault(dmem_access_fault), .misaligned(dmem_misaligned)
    );

    function automatic logic [31:0] word_at(input integer addr);
        word_at = {data_mem.bytes[addr + 3], data_mem.bytes[addr + 2],
                   data_mem.bytes[addr + 1], data_mem.bytes[addr]};
    endfunction

    task automatic check_result;
        if (case_name == "matrix") begin
            for (integer row = 0; row < 4; row++) begin
                for (integer col = 0; col < 4; col++) begin
                    expected = 0;
                    for (integer inner = 0; inner < 4; inner++)
                        expected += (row * 4 + inner + 1) *
                                    (((inner * 4 + col) % 7) + 1);
                    actual = word_at(768 + 4 * (row * 4 + col));
                    if (actual != expected)
                        $fatal(1, "matrix[%0d,%0d]: got %0d expected %0d",
                               row, col, actual, expected);
                end
            end
        end else if (case_name == "stride") begin
            actual = word_at(0);
            if (actual != 65536) $fatal(1, "stride: got %0d expected 65536", actual);
        end else if (case_name == "list") begin
            actual = word_at(0);
            if (actual != 18528) $fatal(1, "list: got %0d expected 18528", actual);
        end else begin
            $fatal(1, "unknown workload %s", case_name);
        end
    endtask

    initial begin
        if (!$value$plusargs("program=%s", program_file) ||
            !$value$plusargs("case=%s", case_name))
            $fatal(1, "missing workload arguments");
        #1;
        $readmemh(program_file, instr_mem.words);
        repeat (2) @(negedge clk);
        rst = 1'b0;
        repeat (20000) @(posedge clk);
        $fatal(1, "workload timeout: %s pc=%08x", case_name, imem_addr);
    end

    always @(negedge clk) begin
        if (!rst) begin
            cycles = cycles + 1;
            if (fault) $fatal(1, "workload core fault: %s pc=%08x", case_name, imem_addr);
            if (dmem_write_en && dmem_addr == 32'h00001000 && dmem_wdata == 1) begin
                check_result();
                $display("WORKLOAD PASS %s cycles=%0d", case_name, cycles);
                $finish;
            end
        end
    end
endmodule
