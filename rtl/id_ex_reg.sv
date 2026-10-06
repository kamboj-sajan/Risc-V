// id_ex_reg.sv - ID/EX pipeline register.
// A flush (branch redirect or load-use bubble) clears valid and every control
// signal with an architectural side effect, so the slot retires nothing.
`include "rv32i_defs.svh"
module id_ex_reg (
    input  logic        clk,
    input  logic        rst,
    input  logic        stall,
    input  logic        flush,
    // payload in
    input  logic        valid_in,
    input  logic [31:0] pc_in,
    input  logic [31:0] instr_in,
    input  logic [4:0]  rs1_in,
    input  logic [4:0]  rs2_in,
    input  logic [4:0]  rd_in,
    input  logic [31:0] rs1_data_in,
    input  logic [31:0] rs2_data_in,
    input  logic [31:0] imm_in,
    input  logic        reg_write_in,
    input  logic        mem_read_in,
    input  logic        mem_write_in,
    input  logic [1:0]  wb_sel_in,
    input  logic [1:0]  a_sel_in,
    input  logic        b_imm_in,
    input  logic [3:0]  alu_ctrl_in,
    input  logic        branch_in,
    input  logic        jal_in,
    input  logic        jalr_in,
    input  logic [2:0]  funct3_in,
    // payload out
    output logic        valid,
    output logic [31:0] pc,
    output logic [31:0] instr,
    output logic [4:0]  rs1,
    output logic [4:0]  rs2,
    output logic [4:0]  rd,
    output logic [31:0] rs1_data,
    output logic [31:0] rs2_data,
    output logic [31:0] imm,
    output logic        reg_write,
    output logic        mem_read,
    output logic        mem_write,
    output logic [1:0]  wb_sel,
    output logic [1:0]  a_sel,
    output logic        b_imm,
    output logic [3:0]  alu_ctrl,
    output logic        branch,
    output logic        jal,
    output logic        jalr,
    output logic [2:0]  funct3
);
  always_ff @(posedge clk) begin
    if (rst || flush) begin
      valid <= 1'b0;  pc <= 32'h0;  instr <= `NOP_INSTR;
      rs1 <= 5'd0;  rs2 <= 5'd0;  rd <= 5'd0;
      rs1_data <= 32'h0;  rs2_data <= 32'h0;  imm <= 32'h0;
      reg_write <= 1'b0;  mem_read <= 1'b0;  mem_write <= 1'b0;
      wb_sel <= `WB_ALU;  a_sel <= `ASEL_RS1;  b_imm <= 1'b0;  alu_ctrl <= `ALU_ADD;
      branch <= 1'b0;  jal <= 1'b0;  jalr <= 1'b0;  funct3 <= 3'b000;
    end else if (!stall) begin
      valid <= valid_in;  pc <= pc_in;  instr <= instr_in;
      rs1 <= rs1_in;  rs2 <= rs2_in;  rd <= rd_in;
      rs1_data <= rs1_data_in;  rs2_data <= rs2_data_in;  imm <= imm_in;
      reg_write <= reg_write_in;  mem_read <= mem_read_in;  mem_write <= mem_write_in;
      wb_sel <= wb_sel_in;  a_sel <= a_sel_in;  b_imm <= b_imm_in;  alu_ctrl <= alu_ctrl_in;
      branch <= branch_in;  jal <= jal_in;  jalr <= jalr_in;  funct3 <= funct3_in;
    end
  end
endmodule
