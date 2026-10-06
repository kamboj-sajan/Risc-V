// assertions.sv - immediate assertions on pipeline invariants.
//
// Written as immediate `assert ... else` statements inside
// always @(posedge clk) so they run in Icarus as well as Verilator.  All
// signals are sampled just before the clock edge (pre-NBA values), so
// "prev_*" holds the value during the previous cycle.
//
//   A1  x0 always reads as zero on both register-file read ports
//   A2  PC is unchanged in the cycle after a stall
//   A3  IF/ID is unchanged in the cycle after a stall (unless flushed)
//   A4  after an ID/EX flush, ID/EX holds an invalid bubble with no
//       RegWrite / MemWrite / MemRead / branch / jump
//   A5  dmem byte enables are zero unless a valid MemWrite is in MEM
//   A6  no EX/MEM forwarding from a load (load-use must have stalled)
//   A7  a committed instruction never commits twice (no repeated PC unless
//       the previous instruction is a jump/branch to itself)
//   A8  commit PC flow: next commit PC is pc+4, or the branch/JAL target
//       (JALR targets are data dependent and only checked by A7)
`include "rv32i_defs.svh"
module assertions (
    input logic        clk,
    input logic        rst,
    input logic [4:0]  rf_raddr1,
    input logic [4:0]  rf_raddr2,
    input logic [31:0] rf_rdata1,
    input logic [31:0] rf_rdata2,
    input logic [31:0] pc,
    input logic        pc_stall,
    input logic        ifid_stall,
    input logic        ifid_flush,
    input logic        ifid_valid,
    input logic [31:0] ifid_pc,
    input logic [31:0] ifid_instr,
    input logic        idex_flush,
    input logic        idex_valid,
    input logic        idex_reg_write,
    input logic        idex_mem_write,
    input logic        idex_mem_read,
    input logic        idex_branch,
    input logic        idex_jal,
    input logic        idex_jalr,
    input logic        exmem_valid,
    input logic        exmem_mem_write,
    input logic        exmem_mem_read,
    input logic [3:0]  dmem_be,
    input logic [1:0]  fwd_a,
    input logic [1:0]  fwd_b,
    input logic        commit_valid,
    input logic [31:0] commit_pc,
    input logic [31:0] commit_instr
);
  int fail_count = 0;
  int checks = 0;

  logic        prev_valid = 1'b0;
  logic        prev_pc_stall, prev_ifid_stall, prev_ifid_flush, prev_idex_flush;
  logic        prev_ifid_valid;
  logic [31:0] prev_pc, prev_ifid_pc, prev_ifid_instr;
  logic        have_commit = 1'b0;
  logic [31:0] last_commit_pc, last_commit_instr;

  function automatic logic [31:0] b_imm(input logic [31:0] i);
    return {{19{i[31]}}, i[31], i[7], i[30:25], i[11:8], 1'b0};
  endfunction
  function automatic logic [31:0] j_imm(input logic [31:0] i);
    return {{11{i[31]}}, i[31], i[19:12], i[20], i[30:21], 1'b0};
  endfunction

  task automatic report(input string msg);
    fail_count++;
    if (fail_count <= 20) $display("ASSERT FAIL @%0t: %s", $time, msg);
  endtask

  always @(posedge clk) begin
    if (rst) begin
      prev_valid  <= 1'b0;
      have_commit <= 1'b0;
    end else begin
      checks++;
      // A1
      if (rf_raddr1 == 5'd0)
        assert (rf_rdata1 == 32'h0) else report($sformatf("A1 x0 read port1 = %08x", rf_rdata1));
      if (rf_raddr2 == 5'd0)
        assert (rf_rdata2 == 32'h0) else report($sformatf("A1 x0 read port2 = %08x", rf_rdata2));

      if (prev_valid) begin
        // A2
        if (prev_pc_stall)
          assert (pc == prev_pc) else report($sformatf("A2 PC moved during stall %08x -> %08x", prev_pc, pc));
        // A3
        if (prev_ifid_stall && !prev_ifid_flush)
          assert (ifid_valid == prev_ifid_valid && ifid_pc == prev_ifid_pc && ifid_instr == prev_ifid_instr)
            else report($sformatf("A3 IF/ID changed during stall pc %08x -> %08x", prev_ifid_pc, ifid_pc));
        // A4
        if (prev_idex_flush)
          assert (!idex_valid && !idex_reg_write && !idex_mem_write && !idex_mem_read &&
                  !idex_branch && !idex_jal && !idex_jalr)
            else report("A4 ID/EX is not a clean bubble after flush");
      end

      // A5
      if (dmem_be != 4'b0000)
        assert (exmem_valid && exmem_mem_write)
          else report($sformatf("A5 dmem write (be=%b) without a valid MemWrite", dmem_be));
      // A6
      if (fwd_a == `FWD_EXMEM || fwd_b == `FWD_EXMEM)
        assert (!exmem_mem_read) else report("A6 EX/MEM forwarding from a load");

      // A7 / A8
      if (commit_valid) begin
        if (have_commit) begin
          logic [6:0] op;
          logic       self_loop;
          op = last_commit_instr[6:0];
          self_loop = (op == `OP_BRANCH && b_imm(last_commit_instr) == 32'h0) ||
                      (op == `OP_JAL    && j_imm(last_commit_instr) == 32'h0) ||
                      (op == `OP_JALR);
          assert (commit_pc != last_commit_pc || self_loop)
            else report($sformatf("A7 PC %08x committed twice in a row", commit_pc));
          case (op)
            `OP_BRANCH: assert (commit_pc == last_commit_pc + 32'd4 ||
                                commit_pc == last_commit_pc + b_imm(last_commit_instr))
                          else report($sformatf("A8 bad PC %08x after branch at %08x", commit_pc, last_commit_pc));
            `OP_JAL:    assert (commit_pc == last_commit_pc + j_imm(last_commit_instr))
                          else report($sformatf("A8 bad PC %08x after JAL at %08x", commit_pc, last_commit_pc));
            `OP_JALR:   ;  // data-dependent target
            default:    assert (commit_pc == last_commit_pc + 32'd4)
                          else report($sformatf("A8 bad PC %08x after %08x", commit_pc, last_commit_pc));
          endcase
        end
        have_commit       <= 1'b1;
        last_commit_pc    <= commit_pc;
        last_commit_instr <= commit_instr;
      end

      prev_valid      <= 1'b1;
      prev_pc_stall   <= pc_stall;
      prev_ifid_stall <= ifid_stall;
      prev_ifid_flush <= ifid_flush;
      prev_idex_flush <= idex_flush;
      prev_pc         <= pc;
      prev_ifid_valid <= ifid_valid;
      prev_ifid_pc    <= ifid_pc;
      prev_ifid_instr <= ifid_instr;
    end
  end
endmodule
