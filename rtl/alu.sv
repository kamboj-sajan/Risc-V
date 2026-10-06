// alu.sv - 32-bit RV32I ALU.  Shift amounts use b[4:0]; SRA and SLT use
// $signed operands explicitly.
`include "rv32i_defs.svh"
module alu (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic [3:0]  alu_ctrl,
    output logic [31:0] result
);
  logic [4:0] shamt;
  assign shamt = b[4:0];

  always_comb begin
    case (alu_ctrl)
      `ALU_ADD:  result = a + b;
      `ALU_SUB:  result = a - b;
      `ALU_SLL:  result = a << shamt;
      `ALU_SLT:  result = {31'b0, $signed(a) < $signed(b)};
      `ALU_SLTU: result = {31'b0, a < b};
      `ALU_XOR:  result = a ^ b;
      `ALU_SRL:  result = a >> shamt;
      `ALU_SRA:  result = $unsigned($signed(a) >>> shamt);
      `ALU_OR:   result = a | b;
      `ALU_AND:  result = a & b;
      default:   result = 32'h0;
    endcase
  end
endmodule
