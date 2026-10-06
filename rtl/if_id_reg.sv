// if_id_reg.sv - IF/ID pipeline register.
//   flush : insert a bubble (valid=0, instr=NOP)   -- has priority over stall
//   stall : hold current contents
`include "rv32i_defs.svh"
module if_id_reg (
    input  logic        clk,
    input  logic        rst,
    input  logic        stall,
    input  logic        flush,
    input  logic        valid_in,
    input  logic [31:0] pc_in,
    input  logic [31:0] instr_in,
    output logic        valid,
    output logic [31:0] pc,
    output logic [31:0] instr
);
  always_ff @(posedge clk) begin
    if (rst || flush) begin
      valid <= 1'b0;
      pc    <= 32'h0;
      instr <= `NOP_INSTR;
    end else if (!stall) begin
      valid <= valid_in;
      pc    <= pc_in;
      instr <= instr_in;
    end
  end
endmodule
