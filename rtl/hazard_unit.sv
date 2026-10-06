// hazard_unit.sv - load-use stall detection (ID) and redirect flush control.
//
// load-use: the instruction in EX (ID/EX) is a load whose rd is a source the
// instruction in ID actually reads -> hold PC and IF/ID, bubble into ID/EX.
// redirect: a taken branch / JAL / JALR resolved in EX -> flush IF/ID and
// ID/EX (2-cycle penalty).  If both were ever asserted together the flush
// wins (the stalled instruction is on the wrong path anyway).  In this
// design they are mutually exclusive -- both are caused by the single
// instruction in ID/EX, which cannot be a load and a jump at once.
module hazard_unit #(
    parameter bit STALL_EN = 1'b1,       // 0 = no load-use interlock (mutation testing)
    parameter bit FLUSH_EN = 1'b1        // 0 = no squash of wrong-path instructions
) (
    input  logic       idex_mem_read,
    input  logic [4:0] idex_rd,
    input  logic [4:0] ifid_rs1,         // zero when the ID instruction has no rs1
    input  logic [4:0] ifid_rs2,         // zero when the ID instruction has no rs2
    input  logic       redirect,         // control transfer taken in EX
    output logic       load_use,         // raw hazard detect (before flush priority)
    output logic       pc_stall,
    output logic       ifid_stall,
    output logic       ifid_flush,
    output logic       idex_flush
);
  assign load_use = STALL_EN && idex_mem_read && idex_rd != 5'd0 &&
                    (idex_rd == ifid_rs1 || idex_rd == ifid_rs2);

  assign pc_stall   = load_use && !redirect;          // flush wins over stall
  assign ifid_stall = load_use && !redirect;
  assign ifid_flush = FLUSH_EN && redirect;
  assign idex_flush = (FLUSH_EN && redirect) || load_use;
endmodule
