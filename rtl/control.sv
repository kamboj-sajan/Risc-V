// control.sv - main decoder: opcode -> datapath control signals.
// FENCE, SYSTEM (ECALL/EBREAK/CSR*) and unknown opcodes decode to a NOP
// (no register write, no memory access, no control transfer).
`include "rv32i_defs.svh"
module control (
    input  logic [6:0] opcode,
    output logic       reg_write,
    output logic       mem_read,
    output logic       mem_write,
    output logic [1:0] wb_sel,
    output logic [1:0] a_sel,
    output logic       b_imm,      // ALU operand B: 1 = immediate, 0 = rs2
    output logic [1:0] alu_op,
    output logic [2:0] imm_sel,
    output logic       branch,
    output logic       jal,
    output logic       jalr,
    output logic       uses_rs1,   // instruction reads rs1 (for hazards/forwarding)
    output logic       uses_rs2    // instruction reads rs2
);
  always_comb begin
    reg_write = 1'b0;  mem_read = 1'b0;  mem_write = 1'b0;
    wb_sel    = `WB_ALU;  a_sel = `ASEL_RS1;  b_imm = 1'b0;
    alu_op    = `ALUOP_ADD;  imm_sel = `IMM_I;
    branch    = 1'b0;  jal = 1'b0;  jalr = 1'b0;
    uses_rs1  = 1'b0;  uses_rs2 = 1'b0;
    case (opcode)
      `OP_LUI:    begin reg_write = 1'b1; a_sel = `ASEL_ZERO; b_imm = 1'b1; imm_sel = `IMM_U; end
      `OP_AUIPC:  begin reg_write = 1'b1; a_sel = `ASEL_PC;   b_imm = 1'b1; imm_sel = `IMM_U; end
      `OP_JAL:    begin reg_write = 1'b1; wb_sel = `WB_PC4; jal = 1'b1; imm_sel = `IMM_J; end
      `OP_JALR:   begin reg_write = 1'b1; wb_sel = `WB_PC4; jalr = 1'b1; imm_sel = `IMM_I;
                        uses_rs1 = 1'b1; end
      `OP_BRANCH: begin branch = 1'b1; imm_sel = `IMM_B; uses_rs1 = 1'b1; uses_rs2 = 1'b1; end
      `OP_LOAD:   begin reg_write = 1'b1; mem_read = 1'b1; wb_sel = `WB_MEM; b_imm = 1'b1;
                        imm_sel = `IMM_I; uses_rs1 = 1'b1; end
      `OP_STORE:  begin mem_write = 1'b1; b_imm = 1'b1; imm_sel = `IMM_S;
                        uses_rs1 = 1'b1; uses_rs2 = 1'b1; end
      `OP_IMM:    begin reg_write = 1'b1; b_imm = 1'b1; alu_op = `ALUOP_IMM; imm_sel = `IMM_I;
                        uses_rs1 = 1'b1; end
      `OP_REG:    begin reg_write = 1'b1; alu_op = `ALUOP_REG; uses_rs1 = 1'b1; uses_rs2 = 1'b1; end
      default:    ;  // FENCE / SYSTEM / unknown: NOP
    endcase
  end
endmodule
