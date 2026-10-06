// ex_mem_reg.sv - EX/MEM pipeline register.
// result = ALU result, or PC+4 for JAL/JALR (the value that will be written).
`include "rv32i_defs.svh"
module ex_mem_reg (
    input  logic        clk,
    input  logic        rst,
    input  logic        stall,
    input  logic        flush,
    input  logic        valid_in,
    input  logic [31:0] pc_in,
    input  logic [31:0] instr_in,
    input  logic [4:0]  rd_in,
    input  logic        reg_write_in,
    input  logic        mem_read_in,
    input  logic        mem_write_in,
    input  logic [1:0]  wb_sel_in,
    input  logic [2:0]  funct3_in,
    input  logic [31:0] result_in,
    input  logic [31:0] store_data_in,
    output logic        valid,
    output logic [31:0] pc,
    output logic [31:0] instr,
    output logic [4:0]  rd,
    output logic        reg_write,
    output logic        mem_read,
    output logic        mem_write,
    output logic [1:0]  wb_sel,
    output logic [2:0]  funct3,
    output logic [31:0] result,
    output logic [31:0] store_data
);
  always_ff @(posedge clk) begin
    if (rst || flush) begin
      valid <= 1'b0;  pc <= 32'h0;  instr <= `NOP_INSTR;  rd <= 5'd0;
      reg_write <= 1'b0;  mem_read <= 1'b0;  mem_write <= 1'b0;  wb_sel <= `WB_ALU;
      funct3 <= 3'b000;  result <= 32'h0;  store_data <= 32'h0;
    end else if (!stall) begin
      valid <= valid_in;  pc <= pc_in;  instr <= instr_in;  rd <= rd_in;
      reg_write <= reg_write_in;  mem_read <= mem_read_in;  mem_write <= mem_write_in;
      wb_sel <= wb_sel_in;  funct3 <= funct3_in;  result <= result_in;
      store_data <= store_data_in;
    end
  end
endmodule
