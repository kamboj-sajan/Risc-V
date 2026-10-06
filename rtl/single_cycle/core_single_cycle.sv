// core_single_cycle.sv - single-cycle RV32I reference core (milestone v0.1).
// Every instruction fetches, decodes, executes, accesses memory and writes
// back in one clock, so CPI is exactly 1.  It reuses the same datapath blocks
// as the pipelined core and exposes the identical commit port.
`include "rv32i_defs.svh"
module core_single_cycle #(
    parameter int IMEM_WORDS = 16384,
    parameter int DMEM_WORDS = 16384
) (
    input  logic        clk,
    input  logic        rst,
    output logic        commit_valid,
    output logic [31:0] commit_pc,
    output logic [31:0] commit_instr,
    output logic [4:0]  commit_rd,
    output logic        commit_we,
    output logic [31:0] commit_wdata,
    output logic        commit_mem_we,
    output logic [31:0] commit_mem_addr,
    output logic [31:0] commit_mem_wdata,
    output logic [3:0]  commit_mem_mask,
    output logic [31:0] perf_cycles,
    output logic [31:0] perf_instret,
    output logic [31:0] perf_stall_cycles,
    output logic [31:0] perf_flush_count
);
  logic [31:0] pc, next_pc, instr, imm, rs1_data, rs2_data, alu_a, alu_b, alu_result;
  logic [31:0] target, wb_data, dmem_rdata, load_data, st_wdata;
  logic [3:0]  be, alu_ctrl;
  logic [4:0]  rs1, rs2, rd;
  logic        reg_write, mem_write, b_imm, branch, jal, jalr, uses_rs1, uses_rs2;
  logic        redirect;
  /* verilator lint_off UNUSEDSIGNAL */
  // cond_true: read only by the testbench coverage model (taken/not-taken).
  // mem_read : only the pipelined core's hazard unit needs it.
  logic        cond_true;
  logic        mem_read;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [1:0]  wb_sel, a_sel, alu_op;
  logic [2:0]  imm_sel;

  pc_reg u_pc (.clk, .rst, .stall(1'b0), .next_pc, .pc);
  imem #(.WORDS(IMEM_WORDS)) u_imem (.addr(pc), .instr);

  control u_control (.opcode(instr[6:0]), .reg_write, .mem_read, .mem_write, .wb_sel, .a_sel,
                     .b_imm, .alu_op, .imm_sel, .branch, .jal, .jalr, .uses_rs1, .uses_rs2);
  imm_gen u_imm (.instr, .imm_sel, .imm);

  assign rs1 = uses_rs1 ? instr[19:15] : 5'd0;
  assign rs2 = uses_rs2 ? instr[24:20] : 5'd0;
  assign rd  = reg_write ? instr[11:7] : 5'd0;

  regfile #(.WRITE_THROUGH(1'b0)) u_rf (.clk, .we(reg_write & ~rst), .waddr(rd), .wdata(wb_data),
                .raddr1(rs1), .raddr2(rs2), .rdata1(rs1_data), .rdata2(rs2_data));

  alu_control u_aluctl (.alu_op, .funct3(instr[14:12]), .funct7_5(instr[30]), .alu_ctrl);
  assign alu_a = (a_sel == `ASEL_PC) ? pc : (a_sel == `ASEL_ZERO) ? 32'h0 : rs1_data;
  assign alu_b = b_imm ? imm : rs2_data;
  alu u_alu (.a(alu_a), .b(alu_b), .alu_ctrl, .result(alu_result));

  branch_unit u_br (.branch, .jal, .jalr, .funct3(instr[14:12]), .rs1(rs1_data), .rs2(rs2_data),
                    .pc, .imm, .cond_true, .redirect, .target);
  assign next_pc = redirect ? target : pc + 32'd4;

  lsu u_lsu (.addr_lo(alu_result[1:0]), .funct3(instr[14:12]), .mem_write(mem_write & ~rst),
             .store_data(rs2_data), .be, .wdata(st_wdata), .rdata(dmem_rdata), .load_data);
  dmem #(.WORDS(DMEM_WORDS)) u_dmem (.clk, .addr(alu_result), .be, .wdata(st_wdata), .rdata(dmem_rdata));

  always_comb begin
    case (wb_sel)
      `WB_MEM: wb_data = load_data;
      `WB_PC4: wb_data = pc + 32'd4;
      default: wb_data = alu_result;
    endcase
  end

  // ---------------- commit port: every non-reset cycle retires one instruction
  assign commit_valid     = ~rst;
  assign commit_pc        = pc;
  assign commit_instr     = instr;
  assign commit_rd        = rd;
  assign commit_we        = reg_write && (rd != 5'd0);
  assign commit_wdata     = wb_data;
  assign commit_mem_we    = mem_write;
  assign commit_mem_addr  = alu_result;
  assign commit_mem_wdata = st_wdata;
  assign commit_mem_mask  = be;

  perf_counters u_perf (.clk, .rst, .retire(commit_valid), .stall(1'b0), .flush(1'b0),
                        .cycles(perf_cycles), .instret(perf_instret),
                        .stall_cycles(perf_stall_cycles), .flush_count(perf_flush_count));
endmodule
