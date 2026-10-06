// tb_top.sv - self-checking testbench for core_top (or core_single_cycle
// when compiled with +define+SINGLE_CYCLE).
//
// plusargs:
//   +hex=<file>         memory image (read by imem/dmem)
//   +commit_log=<file>  commit log, same format as model/rv32i_iss.py
//   +cov=<file>         functional-coverage counters
//   +vcd=<file>         dump waveforms
//   +timeout=<cycles>   default 1,000,000
//
// The run ends when an instruction storing to tohost (0x0001_0000) commits:
// value 1 = PASS, anything else = FAIL.  No tohost store within the timeout
// = TIMEOUT.  The final line printed is parsed by scripts/run_all.py.
`timescale 1ns/1ps
`include "rv32i_defs.svh"
module tb_top #(
    parameter bit FWD_EN   = 1'b1,
    parameter bit STALL_EN = 1'b1,
    parameter bit FLUSH_EN = 1'b1
);
  logic clk = 1'b0;
  logic rst = 1'b1;
  always #5 clk = ~clk;

  logic        commit_valid, commit_we, commit_mem_we;
  logic [31:0] commit_pc, commit_instr, commit_wdata, commit_mem_addr, commit_mem_wdata;
  logic [4:0]  commit_rd;
  logic [3:0]  commit_mem_mask;
  logic [31:0] cycles, instret, stalls, flushes;

`ifdef SINGLE_CYCLE
  core_single_cycle dut (
`else
  core_top #(.FWD_EN(FWD_EN), .STALL_EN(STALL_EN), .FLUSH_EN(FLUSH_EN)) dut (
`endif
      .clk, .rst,
      .commit_valid, .commit_pc, .commit_instr, .commit_rd, .commit_we, .commit_wdata,
      .commit_mem_we, .commit_mem_addr, .commit_mem_wdata, .commit_mem_mask,
      .perf_cycles(cycles), .perf_instret(instret),
      .perf_stall_cycles(stalls), .perf_flush_count(flushes));

  // ------------------------------------------------------------ checkers
`ifdef SINGLE_CYCLE
  assertions u_assert (
      .clk, .rst,
      .rf_raddr1(dut.rs1), .rf_raddr2(dut.rs2), .rf_rdata1(dut.rs1_data), .rf_rdata2(dut.rs2_data),
      .pc(dut.pc), .pc_stall(1'b0), .ifid_stall(1'b0), .ifid_flush(1'b0),
      .ifid_valid(1'b0), .ifid_pc(32'h0), .ifid_instr(32'h0),
      .idex_flush(1'b0), .idex_valid(1'b0), .idex_reg_write(1'b0), .idex_mem_write(1'b0),
      .idex_mem_read(1'b0), .idex_branch(1'b0), .idex_jal(1'b0), .idex_jalr(1'b0),
      .exmem_valid(1'b1), .exmem_mem_write(dut.mem_write), .exmem_mem_read(1'b0),
      .dmem_be(dut.be), .fwd_a(2'b00), .fwd_b(2'b00),
      .commit_valid, .commit_pc, .commit_instr);

  coverage u_cov (
      .clk, .rst, .commit_valid, .commit_instr,
      .ex_valid(commit_valid), .fwd_a(2'b00), .fwd_b(2'b00), .fwd_a_overlap(1'b0), .fwd_b_overlap(1'b0),
      .ex_mem_write(dut.mem_write), .ex_branch(dut.branch), .ex_cond_true(dut.cond_true),
      .ex_jal(dut.jal), .ex_jalr(dut.jalr), .memwb_is_load(1'b0),
      .load_use_stall(1'b0), .flush(1'b0), .stall_flush_collide(1'b0));
`else
  assertions u_assert (
      .clk, .rst,
      .rf_raddr1(dut.id_rs1), .rf_raddr2(dut.id_rs2),
      .rf_rdata1(dut.id_rs1_data), .rf_rdata2(dut.id_rs2_data),
      .pc(dut.pc), .pc_stall(dut.pc_stall), .ifid_stall(dut.ifid_stall), .ifid_flush(dut.ifid_flush),
      .ifid_valid(dut.ifid_valid), .ifid_pc(dut.ifid_pc), .ifid_instr(dut.ifid_instr),
      .idex_flush(dut.idex_flush), .idex_valid(dut.idex_valid),
      .idex_reg_write(dut.idex_reg_write), .idex_mem_write(dut.idex_mem_write),
      .idex_mem_read(dut.idex_mem_read), .idex_branch(dut.idex_branch),
      .idex_jal(dut.idex_jal), .idex_jalr(dut.idex_jalr),
      .exmem_valid(dut.exmem_valid), .exmem_mem_write(dut.exmem_mem_write),
      .exmem_mem_read(dut.exmem_mem_read), .dmem_be(dut.mem_be),
      .fwd_a(dut.fwd_a), .fwd_b(dut.fwd_b),
      .commit_valid, .commit_pc, .commit_instr);

  // Both EX/MEM and MEM/WB hold a matching producer: exercises the priority rule.
  logic fwd_a_overlap, fwd_b_overlap;
  assign fwd_a_overlap = dut.idex_rs1 != 5'd0 &&
      dut.exmem_reg_write && dut.exmem_rd == dut.idex_rs1 &&
      dut.memwb_reg_write && dut.memwb_rd == dut.idex_rs1;
  assign fwd_b_overlap = dut.idex_rs2 != 5'd0 &&
      dut.exmem_reg_write && dut.exmem_rd == dut.idex_rs2 &&
      dut.memwb_reg_write && dut.memwb_rd == dut.idex_rs2;

  coverage u_cov (
      .clk, .rst, .commit_valid, .commit_instr,
      .ex_valid(dut.idex_valid), .fwd_a(dut.fwd_a), .fwd_b(dut.fwd_b),
      .fwd_a_overlap, .fwd_b_overlap,
      .ex_mem_write(dut.idex_mem_write), .ex_branch(dut.idex_branch),
      .ex_cond_true(dut.ex_cond_true), .ex_jal(dut.idex_jal), .ex_jalr(dut.idex_jalr),
      .memwb_is_load(dut.memwb_mem_read),
      .load_use_stall(dut.pc_stall), .flush(dut.ex_redirect),
      .stall_flush_collide(dut.load_use && dut.ex_redirect));
`endif

  // ------------------------------------------------------------ plusargs
  string log_file, cov_file, vcd_file;
  int    timeout = 1000000;
  int    fd = 0;

  initial begin
    if ($value$plusargs("commit_log=%s", log_file)) fd = $fopen(log_file, "w");
    if (!$value$plusargs("cov=%s", cov_file)) cov_file = "";
    if (!$value$plusargs("timeout=%d", timeout)) timeout = 1000000;
    if ($value$plusargs("vcd=%s", vcd_file)) begin
      $dumpfile(vcd_file);
      $dumpvars(0, tb_top);
    end
    repeat (2) @(negedge clk);
    rst = 1'b0;
  end

  // ------------------------------------------------------------ commit log + tohost
  logic        done = 1'b0;
  logic [31:0] tohost_val = 32'h0;

  always @(posedge clk) begin
    if (!rst && commit_valid && !done) begin
      if (fd != 0) begin
        if (commit_mem_we)
          $fwrite(fd, "PC=%08x INSN=%08x RD=x%02d WD=%08x MEM addr=%08x data=%08x mask=%x\n",
                  commit_pc, commit_instr, commit_we ? commit_rd : 5'd0,
                  commit_we ? commit_wdata : 32'h0,
                  commit_mem_addr, commit_mem_wdata, commit_mem_mask);
        else
          $fwrite(fd, "PC=%08x INSN=%08x RD=x%02d WD=%08x\n",
                  commit_pc, commit_instr, commit_we ? commit_rd : 5'd0,
                  commit_we ? commit_wdata : 32'h0);
      end
      if (commit_mem_we && commit_mem_addr == `TOHOST_ADDR) begin
        done       <= 1'b1;
        tohost_val <= commit_mem_wdata;
      end
    end
  end

  // ------------------------------------------------------------ cycle accounting
  // Stall/flush events attributed to instructions that actually commit.
  // EX/MEM and MEM/WB never stall, so the instruction in EX at cycle t is
  // the one committing at t+2: delaying the EX-stage events by two cycles
  // lines them up with the commit port.  (The hardware counters also count
  // events of instructions younger than the final tohost store, e.g. the
  // "j ." after it, which never retire.)
  logic redir_d1 = 1'b0, redir_d2 = 1'b0, stall_d1 = 1'b0, stall_d2 = 1'b0;
  int   committed_flushes = 0, committed_stalls = 0;
`ifndef SINGLE_CYCLE
  always @(posedge clk) begin
    if (rst) begin
      redir_d1 <= 1'b0; redir_d2 <= 1'b0; stall_d1 <= 1'b0; stall_d2 <= 1'b0;
    end else begin
      if (commit_valid && !done && redir_d2) committed_flushes++;
      if (commit_valid && !done && stall_d2) committed_stalls++;
      redir_d1 <= dut.ex_redirect;  redir_d2 <= redir_d1;
      stall_d1 <= dut.pc_stall;     stall_d2 <= stall_d1;
    end
  end
`endif

  // ------------------------------------------------------------ end of test
  // Sampled on the falling edge so the counters already include the cycle in
  // which the tohost store retired.
  always @(negedge clk) begin
    if (done)
      finish_sim(tohost_val == 32'd1 ? "PASS" : "FAIL");
    else if (!rst && cycles >= timeout)
      finish_sim("TIMEOUT");
  end

  task automatic finish_sim(input string status);
    int expected_cycles;
    begin
`ifdef SINGLE_CYCLE
      expected_cycles = instret;
`else
      // 4 fill cycles + 1 per retired instruction + 1 per load-use bubble
      // + 2 per redirect, counting only events of committed instructions
      expected_cycles = instret + 4 + committed_stalls + 2 * committed_flushes;
`endif
      if (status != "TIMEOUT" && FLUSH_EN && expected_cycles != cycles) begin
        $display("ASSERT FAIL: cycle accounting cycles=%0d expected=%0d", cycles, expected_cycles);
        u_assert.fail_count++;
      end
      $display("TB RESULT: %s tohost=%08x cycles=%0d instret=%0d stalls=%0d flushes=%0d",
               status, tohost_val, cycles, instret, stalls, flushes);
      $display("ASSERTION FAILURES: %0d", u_assert.fail_count);
      if (cov_file != "") u_cov.dump(cov_file);
      if (fd != 0) $fclose(fd);
      $finish;
    end
  endtask
endmodule
