// imm_gen.sv - immediate generator for the I/S/B/U/J formats.
`include "rv32i_defs.svh"
module imm_gen (
    /* verilator lint_off UNUSEDSIGNAL */
    // instr[6:0] (opcode) never contributes to an immediate.
    input  logic [31:0] instr,
    /* verilator lint_on UNUSEDSIGNAL */
    input  logic [2:0]  imm_sel,
    output logic [31:0] imm
);
  always_comb begin
    case (imm_sel)
      `IMM_I:  imm = {{20{instr[31]}}, instr[31:20]};
      `IMM_S:  imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
      `IMM_B:  imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
      `IMM_U:  imm = {instr[31:12], 12'b0};
      `IMM_J:  imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
      default: imm = 32'h0;
    endcase
  end
endmodule
