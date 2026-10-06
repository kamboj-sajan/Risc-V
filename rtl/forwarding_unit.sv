// forwarding_unit.sv - EX-stage operand bypass select.
//   2'b10 : forward EX/MEM result      (highest priority: youngest producer)
//   2'b01 : forward MEM/WB write value  (load data / PC+4 / ALU result)
//   2'b00 : use the register-file value read in ID
// Never forwards for rd == x0.  rs1/rs2 are already zeroed in ID for
// instructions that do not read them, so they never match.
`include "rv32i_defs.svh"
module forwarding_unit #(
    parameter bit FWD_EN = 1'b1          // 0 = forwarding disabled (mutation testing)
) (
    input  logic [4:0] idex_rs1,
    input  logic [4:0] idex_rs2,
    input  logic       exmem_reg_write,
    input  logic [4:0] exmem_rd,
    input  logic       memwb_reg_write,
    input  logic [4:0] memwb_rd,
    output logic [1:0] fwd_a,
    output logic [1:0] fwd_b
);
  always_comb begin
    if (FWD_EN && exmem_reg_write && exmem_rd != 5'd0 && exmem_rd == idex_rs1)      fwd_a = `FWD_EXMEM;
    else if (FWD_EN && memwb_reg_write && memwb_rd != 5'd0 && memwb_rd == idex_rs1) fwd_a = `FWD_MEMWB;
    else                                                                             fwd_a = `FWD_RF;

    if (FWD_EN && exmem_reg_write && exmem_rd != 5'd0 && exmem_rd == idex_rs2)      fwd_b = `FWD_EXMEM;
    else if (FWD_EN && memwb_reg_write && memwb_rd != 5'd0 && memwb_rd == idex_rs2) fwd_b = `FWD_MEMWB;
    else                                                                             fwd_b = `FWD_RF;
  end
endmodule
