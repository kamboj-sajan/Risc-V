// core_top.sv - 5-stage pipelined RV32I core (IF ID EX MEM WB).
//
//  * Harvard: imem (fetch) and dmem (load/store), both combinational read.
//  * Forwarding into EX for ALU operands and store data:
//      EX/MEM result > MEM/WB write value > register file.
//  * Load-use hazard detected in ID: 1-cycle stall + bubble.
//  * Branches / JAL / JALR resolve in EX: redirect PC, flush IF/ID + ID/EX
//    (2-cycle penalty, always-not-taken fetch).
//  * Commit port driven from WB; bubbles (valid=0) never commit.
//
// FWD_EN / STALL_EN / FLUSH_EN exist only so the regression can prove the
// hazard tests are sensitive (mutation runs); the shipped core uses 1/1/1.
`include "rv32i_defs.svh"
module core_top #(
    parameter bit FWD_EN     = 1'b1,
    parameter bit STALL_EN   = 1'b1,
    parameter bit FLUSH_EN   = 1'b1,
    parameter int IMEM_WORDS = 16384,
    parameter int DMEM_WORDS = 16384
) (
    input  logic        clk,
    input  logic        rst,
    // ---- commit (retirement) port, from WB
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
    // ---- performance counters
    output logic [31:0] perf_cycles,
    output logic [31:0] perf_instret,
    output logic [31:0] perf_stall_cycles,
    output logic [31:0] perf_flush_count
);
  // ======================================================== hazard control
  logic pc_stall, ifid_stall, ifid_flush, idex_flush;
  /* verilator lint_off UNUSEDSIGNAL */
  // Raw load-use detect (before flush priority): observed only by the
  // testbench coverage model (stall/flush same-cycle bin).
  logic load_use;
  /* verilator lint_on UNUSEDSIGNAL */
  logic ex_redirect;
  logic [31:0] ex_target;

  // ================================================================= IF
  logic [31:0] pc, next_pc, if_instr;

  assign next_pc = ex_redirect ? ex_target : pc + 32'd4;

  pc_reg u_pc (.clk, .rst, .stall(pc_stall), .next_pc, .pc);
  imem #(.WORDS(IMEM_WORDS)) u_imem (.addr(pc), .instr(if_instr));

  logic        ifid_valid;
  logic [31:0] ifid_pc, ifid_instr;

  if_id_reg u_if_id (.clk, .rst, .stall(ifid_stall), .flush(ifid_flush),
                     .valid_in(1'b1), .pc_in(pc), .instr_in(if_instr),
                     .valid(ifid_valid), .pc(ifid_pc), .instr(ifid_instr));

  // ================================================================= ID
  logic        id_reg_write_raw, id_mem_read_raw, id_mem_write_raw, id_branch_raw;
  logic        id_jal_raw, id_jalr_raw, id_uses_rs1_raw, id_uses_rs2_raw;
  logic [1:0]  id_wb_sel, id_a_sel, id_alu_op;
  logic        id_b_imm;
  logic [2:0]  id_imm_sel;
  logic [3:0]  id_alu_ctrl;
  logic [31:0] id_imm, id_rs1_data, id_rs2_data;
  logic [4:0]  id_rs1, id_rs2, id_rd;
  logic        id_reg_write, id_mem_read, id_mem_write, id_branch, id_jal, id_jalr;

  control u_control (.opcode(ifid_instr[6:0]),
                     .reg_write(id_reg_write_raw), .mem_read(id_mem_read_raw),
                     .mem_write(id_mem_write_raw), .wb_sel(id_wb_sel), .a_sel(id_a_sel),
                     .b_imm(id_b_imm), .alu_op(id_alu_op), .imm_sel(id_imm_sel),
                     .branch(id_branch_raw), .jal(id_jal_raw), .jalr(id_jalr_raw),
                     .uses_rs1(id_uses_rs1_raw), .uses_rs2(id_uses_rs2_raw));

  // A bubble in IF/ID has no side effects and no register dependencies.
  assign id_reg_write = ifid_valid & id_reg_write_raw;
  assign id_mem_read  = ifid_valid & id_mem_read_raw;
  assign id_mem_write = ifid_valid & id_mem_write_raw;
  assign id_branch    = ifid_valid & id_branch_raw;
  assign id_jal       = ifid_valid & id_jal_raw;
  assign id_jalr      = ifid_valid & id_jalr_raw;
  // Source/destination fields are zeroed when unused, so the immediate bits
  // of e.g. LUI/JAL can never trigger a false stall or forward.
  assign id_rs1 = (ifid_valid & id_uses_rs1_raw) ? ifid_instr[19:15] : 5'd0;
  assign id_rs2 = (ifid_valid & id_uses_rs2_raw) ? ifid_instr[24:20] : 5'd0;
  assign id_rd  = id_reg_write ? ifid_instr[11:7] : 5'd0;

  imm_gen     u_imm    (.instr(ifid_instr), .imm_sel(id_imm_sel), .imm(id_imm));
  alu_control u_aluctl (.alu_op(id_alu_op), .funct3(ifid_instr[14:12]),
                        .funct7_5(ifid_instr[30]), .alu_ctrl(id_alu_ctrl));

  // WB-stage signals (declared here: the regfile write port lives in WB)
  logic        memwb_valid, memwb_reg_write, memwb_mem_write;
  /* verilator lint_off UNUSEDSIGNAL */
  // MEM/WB "is a load" flag: carried for waveform debug and read by the
  // testbench coverage model (load-data forwarding bin); no logic uses it.
  logic        memwb_mem_read;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [31:0] memwb_pc, memwb_instr, memwb_wb_data, memwb_mem_addr, memwb_mem_wdata;
  logic [4:0]  memwb_rd;
  logic [3:0]  memwb_mem_mask;

  regfile u_rf (.clk, .we(memwb_reg_write), .waddr(memwb_rd), .wdata(memwb_wb_data),
                .raddr1(id_rs1), .raddr2(id_rs2), .rdata1(id_rs1_data), .rdata2(id_rs2_data));

  // ID/EX outputs
  logic        idex_valid, idex_reg_write, idex_mem_read, idex_mem_write, idex_b_imm;
  logic        idex_branch, idex_jal, idex_jalr;
  logic [31:0] idex_pc, idex_instr, idex_rs1_data, idex_rs2_data, idex_imm;
  logic [4:0]  idex_rs1, idex_rs2, idex_rd;
  logic [1:0]  idex_wb_sel, idex_a_sel;
  logic [3:0]  idex_alu_ctrl;
  logic [2:0]  idex_funct3;

  hazard_unit #(.STALL_EN(STALL_EN), .FLUSH_EN(FLUSH_EN)) u_hazard (
      .idex_mem_read(idex_mem_read), .idex_rd(idex_rd),
      .ifid_rs1(id_rs1), .ifid_rs2(id_rs2), .redirect(ex_redirect),
      .load_use, .pc_stall, .ifid_stall, .ifid_flush, .idex_flush);

  id_ex_reg u_id_ex (
      .clk, .rst, .stall(1'b0), .flush(idex_flush),
      .valid_in(ifid_valid), .pc_in(ifid_pc), .instr_in(ifid_instr),
      .rs1_in(id_rs1), .rs2_in(id_rs2), .rd_in(id_rd),
      .rs1_data_in(id_rs1_data), .rs2_data_in(id_rs2_data), .imm_in(id_imm),
      .reg_write_in(id_reg_write), .mem_read_in(id_mem_read), .mem_write_in(id_mem_write),
      .wb_sel_in(id_wb_sel), .a_sel_in(id_a_sel), .b_imm_in(id_b_imm), .alu_ctrl_in(id_alu_ctrl),
      .branch_in(id_branch), .jal_in(id_jal), .jalr_in(id_jalr), .funct3_in(ifid_instr[14:12]),
      .valid(idex_valid), .pc(idex_pc), .instr(idex_instr),
      .rs1(idex_rs1), .rs2(idex_rs2), .rd(idex_rd),
      .rs1_data(idex_rs1_data), .rs2_data(idex_rs2_data), .imm(idex_imm),
      .reg_write(idex_reg_write), .mem_read(idex_mem_read), .mem_write(idex_mem_write),
      .wb_sel(idex_wb_sel), .a_sel(idex_a_sel), .b_imm(idex_b_imm), .alu_ctrl(idex_alu_ctrl),
      .branch(idex_branch), .jal(idex_jal), .jalr(idex_jalr), .funct3(idex_funct3));

  // ================================================================= EX
  logic        exmem_valid, exmem_reg_write, exmem_mem_read, exmem_mem_write;
  logic [31:0] exmem_pc, exmem_instr, exmem_result, exmem_store_data;
  logic [4:0]  exmem_rd;
  logic [1:0]  exmem_wb_sel;
  logic [2:0]  exmem_funct3;

  logic [1:0]  fwd_a, fwd_b;
  logic [31:0] ex_rs1_val, ex_rs2_val, ex_alu_a, ex_alu_b, ex_alu_result, ex_result;
  /* verilator lint_off UNUSEDSIGNAL */
  // Branch comparison result: redirect already folds it in; kept as a named
  // signal for the testbench's taken / not-taken coverage bins.
  logic        ex_cond_true;
  /* verilator lint_on UNUSEDSIGNAL */

  forwarding_unit #(.FWD_EN(FWD_EN)) u_fwd (
      .idex_rs1, .idex_rs2,
      .exmem_reg_write, .exmem_rd, .memwb_reg_write, .memwb_rd,
      .fwd_a, .fwd_b);

  always_comb begin
    case (fwd_a)
      `FWD_EXMEM: ex_rs1_val = exmem_result;
      `FWD_MEMWB: ex_rs1_val = memwb_wb_data;
      default:    ex_rs1_val = idex_rs1_data;
    endcase
    case (fwd_b)
      `FWD_EXMEM: ex_rs2_val = exmem_result;
      `FWD_MEMWB: ex_rs2_val = memwb_wb_data;
      default:    ex_rs2_val = idex_rs2_data;
    endcase
  end

  assign ex_alu_a = (idex_a_sel == `ASEL_PC)   ? idex_pc :      // AUIPC uses its own PC
                    (idex_a_sel == `ASEL_ZERO) ? 32'h0   : ex_rs1_val;
  assign ex_alu_b = idex_b_imm ? idex_imm : ex_rs2_val;

  alu u_alu (.a(ex_alu_a), .b(ex_alu_b), .alu_ctrl(idex_alu_ctrl), .result(ex_alu_result));

  branch_unit u_br (.branch(idex_branch), .jal(idex_jal), .jalr(idex_jalr),
                    .funct3(idex_funct3), .rs1(ex_rs1_val), .rs2(ex_rs2_val),
                    .pc(idex_pc), .imm(idex_imm),
                    .cond_true(ex_cond_true), .redirect(ex_redirect), .target(ex_target));

  // JAL/JALR write PC+4; everything else writes the ALU result.  This is the
  // value later forwarded from EX/MEM.
  assign ex_result = (idex_wb_sel == `WB_PC4) ? idex_pc + 32'd4 : ex_alu_result;

  ex_mem_reg u_ex_mem (
      .clk, .rst, .stall(1'b0), .flush(1'b0),
      .valid_in(idex_valid), .pc_in(idex_pc), .instr_in(idex_instr), .rd_in(idex_rd),
      .reg_write_in(idex_reg_write), .mem_read_in(idex_mem_read), .mem_write_in(idex_mem_write),
      .wb_sel_in(idex_wb_sel), .funct3_in(idex_funct3), .result_in(ex_result),
      .store_data_in(ex_rs2_val),
      .valid(exmem_valid), .pc(exmem_pc), .instr(exmem_instr), .rd(exmem_rd),
      .reg_write(exmem_reg_write), .mem_read(exmem_mem_read), .mem_write(exmem_mem_write),
      .wb_sel(exmem_wb_sel), .funct3(exmem_funct3), .result(exmem_result),
      .store_data(exmem_store_data));

  // ================================================================= MEM
  logic [3:0]  mem_be;
  logic [31:0] mem_wdata, mem_rdata, mem_load_data, mem_wb_data;

  lsu u_lsu (.addr_lo(exmem_result[1:0]), .funct3(exmem_funct3), .mem_write(exmem_mem_write),
             .store_data(exmem_store_data), .be(mem_be), .wdata(mem_wdata),
             .rdata(mem_rdata), .load_data(mem_load_data));

  dmem #(.WORDS(DMEM_WORDS)) u_dmem (.clk, .addr(exmem_result), .be(mem_be),
                                     .wdata(mem_wdata), .rdata(mem_rdata));

  assign mem_wb_data = (exmem_wb_sel == `WB_MEM) ? mem_load_data : exmem_result;

  mem_wb_reg u_mem_wb (
      .clk, .rst, .stall(1'b0), .flush(1'b0),
      .valid_in(exmem_valid), .pc_in(exmem_pc), .instr_in(exmem_instr), .rd_in(exmem_rd),
      .reg_write_in(exmem_reg_write), .mem_read_in(exmem_mem_read), .wb_data_in(mem_wb_data),
      .mem_write_in(exmem_mem_write), .mem_addr_in(exmem_result), .mem_wdata_in(mem_wdata),
      .mem_mask_in(mem_be),
      .valid(memwb_valid), .pc(memwb_pc), .instr(memwb_instr), .rd(memwb_rd),
      .reg_write(memwb_reg_write), .mem_read(memwb_mem_read), .wb_data(memwb_wb_data),
      .mem_write(memwb_mem_write), .mem_addr(memwb_mem_addr), .mem_wdata(memwb_mem_wdata),
      .mem_mask(memwb_mem_mask));

  // ================================================================= WB / commit
  assign commit_valid     = memwb_valid;
  assign commit_pc        = memwb_pc;
  assign commit_instr     = memwb_instr;
  assign commit_rd        = memwb_rd;
  assign commit_we        = memwb_reg_write && (memwb_rd != 5'd0);
  assign commit_wdata     = memwb_wb_data;
  assign commit_mem_we    = memwb_mem_write;
  assign commit_mem_addr  = memwb_mem_addr;
  assign commit_mem_wdata = memwb_mem_wdata;
  assign commit_mem_mask  = memwb_mem_mask;

  perf_counters u_perf (.clk, .rst, .retire(commit_valid), .stall(pc_stall), .flush(ex_redirect),
                        .cycles(perf_cycles), .instret(perf_instret),
                        .stall_cycles(perf_stall_cycles), .flush_count(perf_flush_count));
endmodule
