// branch_unit.sv - branch comparison and control-transfer target (EX stage).
//   branch target / JAL target : pc + imm
//   JALR target                : (rs1 + imm) & ~1
// redirect = taken conditional branch | JAL | JALR.
module branch_unit (
    input  logic        branch,
    input  logic        jal,
    input  logic        jalr,
    input  logic [2:0]  funct3,
    input  logic [31:0] rs1,
    input  logic [31:0] rs2,
    input  logic [31:0] pc,
    input  logic [31:0] imm,
    output logic        cond_true,   // comparison result (valid when branch=1)
    output logic        redirect,
    output logic [31:0] target
);
  always_comb begin
    case (funct3)
      3'b000:  cond_true = (rs1 == rs2);                     // BEQ
      3'b001:  cond_true = (rs1 != rs2);                     // BNE
      3'b100:  cond_true = ($signed(rs1) <  $signed(rs2));   // BLT
      3'b101:  cond_true = ($signed(rs1) >= $signed(rs2));   // BGE
      3'b110:  cond_true = (rs1 <  rs2);                     // BLTU
      3'b111:  cond_true = (rs1 >= rs2);                     // BGEU
      default: cond_true = 1'b0;                             // reserved: never taken
    endcase
  end

  /* verilator lint_off UNUSEDSIGNAL */
  // Bit 0 of rs1+imm is discarded on purpose: JALR target = (rs1+imm) & ~1.
  logic [31:0] jalr_sum;
  /* verilator lint_on UNUSEDSIGNAL */
  assign jalr_sum = rs1 + imm;
  assign redirect = (branch & cond_true) | jal | jalr;
  assign target   = jalr ? {jalr_sum[31:1], 1'b0} : (pc + imm);
endmodule
