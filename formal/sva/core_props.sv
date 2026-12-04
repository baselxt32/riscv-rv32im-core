module core_props #(
    parameter logic [31:0] RESET_PC = 32'b0
) (
    input logic clk, rst, fault, uart_stall, m_stall, m_busy,
    input logic load_use_stall, ex_redirect, ex_misaligned, trap_event,
    input logic ifid_valid, idex_valid, exmem_valid, memwb_valid,
    input logic [31:0] pc, ifid_pc, ifid_instr, idex_instr,
    input logic [4:0] idex_rs1, idex_rs2, exmem_rd, memwb_rd,
    input logic exmem_reg_write, exmem_mem_read, memwb_reg_write,
    input logic [31:0] ex_rs1, ex_rs2, ex_forward_value,
    input logic [31:0] ex_target, idex_pc,
    input logic [31:0] mepc, mcause, mtval,
    input logic [31:0] x0,
    input logic rf_write, dmem_write, uart_write,
    input logic exmem_trap
);
    a_reset: assert property (@(posedge clk)
        disable iff (rst) !$past(rst) ||
        (pc == RESET_PC && !ifid_valid && !idex_valid &&
         !exmem_valid && !memwb_valid));

    a_x0: assert property (@(posedge clk)
        disable iff (rst) x0 == 32'b0);

    a_load_use: assert property (@(posedge clk)
        disable iff (rst)
        !$past(!rst && load_use_stall && !fault && !uart_stall &&
               !ex_redirect && !trap_event) ||
        (!idex_valid && !load_use_stall && pc == $past(pc) &&
         ifid_pc == $past(ifid_pc) && ifid_instr == $past(ifid_instr)));

    a_bubble_mem: assert property (@(posedge clk)
        disable iff (rst) exmem_valid || (!dmem_write && !uart_write));

    a_bubble_wb: assert property (@(posedge clk)
        disable iff (rst) memwb_valid || !rf_write);

    a_m_busy: assert property (@(posedge clk)
        disable iff (rst)
        !(m_busy && idex_valid && !fault && !uart_stall) || m_stall);

    a_m_hold: assert property (@(posedge clk)
        disable iff (rst)
        !$past(!rst && m_busy && idex_valid && !fault && !uart_stall) ||
        (pc == $past(pc) && ifid_valid == $past(ifid_valid) &&
         ifid_instr == $past(ifid_instr) && idex_valid == $past(idex_valid)));

    a_forward_rs1: assert property (@(posedge clk)
        disable iff (rst)
        !(idex_valid && exmem_valid && exmem_reg_write &&
          !exmem_mem_read && exmem_rd != 5'd0 && idex_rs1 == exmem_rd) ||
        ex_rs1 == ex_forward_value);

    a_forward_rs2: assert property (@(posedge clk)
        disable iff (rst)
        !(idex_valid && exmem_valid && exmem_reg_write &&
          !exmem_mem_read && exmem_rd != 5'd0 && idex_rs2 == exmem_rd) ||
        ex_rs2 == ex_forward_value);

    a_redirect_flush: assert property (@(posedge clk)
        disable iff (rst)
        !$past(!rst && ex_redirect && !fault && !uart_stall) ||
        (!ifid_valid && !idex_valid && exmem_valid == $past(idex_valid)));

    a_pc_aligned: assert property (@(posedge clk)
        disable iff (rst) pc[1:0] == 2'b00);

    a_target_trap: assert property (@(posedge clk)
        disable iff (rst)
        !$past(!rst && ex_misaligned && !fault && !uart_stall) ||
        (mepc == {$past(idex_pc[31:2]), 2'b00} &&
         mcause == 32'd0 && mtval == $past(ex_target) &&
         exmem_trap && !exmem_reg_write));

    c_load_use: cover property (@(posedge clk)
        !rst && load_use_stall && !trap_event && !fault && !uart_stall);
    c_redirect: cover property (@(posedge clk)
        !rst && idex_instr[6:0] == 7'h63 && ex_redirect &&
        !ex_misaligned && !fault);
    c_div_busy: cover property (@(posedge clk) !rst && m_busy && idex_valid && idex_instr[14]);
    c_target_trap: cover property (@(posedge clk) !rst && ex_misaligned && !fault);
endmodule

bind pipeline_core core_props #(.RESET_PC(RESET_PC)) core_props_i (
    .clk(clk), .rst(rst), .fault(fault), .uart_stall(uart_stall),
    .m_stall(m_stall), .m_busy(m_busy), .load_use_stall(load_use_stall),
    .ex_redirect(ex_redirect), .ex_misaligned(ex_misaligned),
    .trap_event(trap_event),
    .ifid_valid(ifid_valid), .idex_valid(idex_valid),
    .exmem_valid(exmem_valid), .memwb_valid(memwb_valid),
    .pc(pc), .ifid_pc(ifid_pc), .ifid_instr(ifid_instr),
    .idex_instr(idex_instr),
    .idex_rs1(idex_rs1), .idex_rs2(idex_rs2),
    .exmem_rd(exmem_rd), .memwb_rd(memwb_rd),
    .exmem_reg_write(exmem_reg_write), .exmem_mem_read(exmem_mem_read),
    .memwb_reg_write(memwb_reg_write),
    .ex_rs1(ex_rs1), .ex_rs2(ex_rs2), .ex_forward_value(ex_forward_value),
    .ex_target(ex_target), .idex_pc(idex_pc),
    .mepc(csrs.mepc), .mcause(csrs.mcause), .mtval(csrs.mtval),
    .x0(rf.regs[0]),
    .rf_write(rf.write_enable),
    .dmem_write(dmem_write_en), .uart_write(uart_write),
    .exmem_trap(exmem_trap)
);
