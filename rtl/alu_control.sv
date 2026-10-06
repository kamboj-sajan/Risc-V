// alu_control.sv - ALUOp + funct3 + funct7[5] (instr[30]) -> ALU operation.
// For I-type, instr[30] only matters for shifts: SRAI vs SRLI differ only in
// imm[10] (= instr[30]); ADDI never becomes SUB.
`include "rv32i_defs.svh"
module alu_control (
    input  logic [1:0] alu_op,
    input  logic [2:0] funct3,
    input  logic       funct7_5,
    output logic [3:0] alu_ctrl
);
  always_comb begin
    alu_ctrl = `ALU_ADD;
    if (alu_op == `ALUOP_REG || alu_op == `ALUOP_IMM) begin
      case (funct3)
        3'b000: alu_ctrl = (alu_op == `ALUOP_REG && funct7_5) ? `ALU_SUB : `ALU_ADD;
        3'b001: alu_ctrl = `ALU_SLL;
        3'b010: alu_ctrl = `ALU_SLT;
        3'b011: alu_ctrl = `ALU_SLTU;
        3'b100: alu_ctrl = `ALU_XOR;
        3'b101: alu_ctrl = funct7_5 ? `ALU_SRA : `ALU_SRL;
        3'b110: alu_ctrl = `ALU_OR;
        3'b111: alu_ctrl = `ALU_AND;
        default: alu_ctrl = `ALU_ADD;
      endcase
    end
  end
endmodule
