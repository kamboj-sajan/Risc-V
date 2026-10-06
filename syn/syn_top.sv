// syn_top.sv - FPGA timing wrapper (synthesis only, not part of the core).
// Folds the ~300 commit/perf-counter output bits into 8 registered pins so
// the design fits a package and no logic is optimised away; all timing paths
// of interest are then register-to-register inside the core.
module syn_top #(
    parameter bit SINGLE = 1'b0
) (
    input  logic       clk,
    input  logic       rst,
    output logic [7:0] sig
);
  logic        commit_valid, commit_we, commit_mem_we;
  logic [31:0] commit_pc, commit_instr, commit_wdata, commit_mem_addr, commit_mem_wdata;
  logic [4:0]  commit_rd;
  logic [3:0]  commit_mem_mask;
  logic [31:0] cyc, ret, stl, fls;

  generate
    if (SINGLE) begin : g_sc
      core_single_cycle #(.IMEM_WORDS(256), .DMEM_WORDS(256)) u_core (.*,
          .perf_cycles(cyc), .perf_instret(ret), .perf_stall_cycles(stl), .perf_flush_count(fls));
    end else begin : g_pipe
      core_top #(.IMEM_WORDS(256), .DMEM_WORDS(256)) u_core (.*,
          .perf_cycles(cyc), .perf_instret(ret), .perf_stall_cycles(stl), .perf_flush_count(fls));
    end
  endgenerate

  logic [255:0] all;
  assign all = {commit_valid, commit_we, commit_mem_we, commit_rd, commit_mem_mask,
                commit_pc, commit_instr, commit_wdata, commit_mem_addr, commit_mem_wdata,
                ret, stl ^ fls ^ cyc};
  logic [7:0] fold;
  always_comb begin
    fold = '0;
    for (int i = 0; i < 32; i++) fold = fold ^ all[i*8 +: 8];
  end
  always_ff @(posedge clk) sig <= fold;
endmodule
