// rv32i_defs.svh - shared encodings for the rv32i-pipelined-core.
// Plain `defines (not a package) so the same RTL reads cleanly in all of
// Icarus, Yosys and the Verilator linter.
`ifndef RV32I_DEFS_SVH
`define RV32I_DEFS_SVH

// ---- base opcodes (instr[6:0])
`define OP_LUI     7'b0110111
`define OP_AUIPC   7'b0010111
`define OP_JAL     7'b1101111
`define OP_JALR    7'b1100111
`define OP_BRANCH  7'b1100011
`define OP_LOAD    7'b0000011
`define OP_STORE   7'b0100011
`define OP_IMM     7'b0010011
`define OP_REG     7'b0110011
`define OP_FENCE   7'b0001111
`define OP_SYSTEM  7'b1110011

// ---- ALU operations (alu_control -> alu)
`define ALU_ADD    4'd0
`define ALU_SUB    4'd1
`define ALU_SLL    4'd2
`define ALU_SLT    4'd3
`define ALU_SLTU   4'd4
`define ALU_XOR    4'd5
`define ALU_SRL    4'd6
`define ALU_SRA    4'd7
`define ALU_OR     4'd8
`define ALU_AND    4'd9

// ---- ALUOp (control -> alu_control)
`define ALUOP_ADD  2'b00   // address / LUI / AUIPC arithmetic
`define ALUOP_REG  2'b10   // R-type: funct3 + funct7[5]
`define ALUOP_IMM  2'b11   // I-type ALU: funct3 (+ imm[10] for SRAI)

// ---- immediate formats (imm_gen)
`define IMM_I      3'd0
`define IMM_S      3'd1
`define IMM_B      3'd2
`define IMM_U      3'd3
`define IMM_J      3'd4

// ---- ALU operand A select
`define ASEL_RS1   2'd0
`define ASEL_PC    2'd1
`define ASEL_ZERO  2'd2

// ---- write-back select
`define WB_ALU     2'd0
`define WB_MEM     2'd1
`define WB_PC4     2'd2

// ---- forwarding mux select (spec encoding)
`define FWD_RF     2'b00
`define FWD_MEMWB  2'b01
`define FWD_EXMEM  2'b10

`define NOP_INSTR  32'h0000_0013   // addi x0, x0, 0
`define TOHOST_ADDR 32'h0001_0000

`endif
