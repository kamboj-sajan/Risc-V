// coverage.sv - functional coverage counters (plain counters, no covergroups,
// so it runs on Icarus).  dump() writes "name count" lines that
// scripts/run_all.py sums over the regression.
//
// Hazard bins are sampled per cycle on the instruction currently in EX
// (bubbles excluded), so each dynamic instruction is counted at most once.
`include "rv32i_defs.svh"
module coverage (
    input logic        clk,
    input logic        rst,
    input logic        commit_valid,
    input logic [31:0] commit_instr,
    input logic        ex_valid,
    input logic [1:0]  fwd_a,
    input logic [1:0]  fwd_b,
    input logic        fwd_a_overlap,       // EX/MEM and MEM/WB both match rs1
    input logic        fwd_b_overlap,       // ... rs2
    input logic        ex_mem_write,
    input logic        ex_branch,
    input logic        ex_cond_true,
    input logic        ex_jal,
    input logic        ex_jalr,
    input logic        memwb_is_load,
    input logic        load_use_stall,
    input logic        flush,
    input logic        stall_flush_collide
);
  localparam int NINSN = 42;
  int insn_cnt [0:NINSN-1];

  int fwd_exmem_rs1 = 0, fwd_exmem_rs2 = 0, fwd_memwb_rs1 = 0, fwd_memwb_rs2 = 0;
  int fwd_store_data = 0, fwd_priority = 0, fwd_load_data = 0;
  int fwd_into_branch = 0, fwd_into_jalr = 0;
  int load_use_stall_cnt = 0, branch_taken = 0, branch_not_taken = 0;
  int jal_cnt = 0, jalr_cnt = 0, flush_cnt = 0, collide_cnt = 0;

  initial for (int k = 0; k < NINSN; k++) insn_cnt[k] = 0;

  function automatic int insn_idx(input logic [31:0] i);
    logic [2:0] f3;
    logic       f7;
    f3 = i[14:12];
    f7 = i[30];
    case (i[6:0])
      `OP_LUI:    return 0;
      `OP_AUIPC:  return 1;
      `OP_JAL:    return 2;
      `OP_JALR:   return 3;
      `OP_BRANCH: case (f3) 3'd0: return 4;  3'd1: return 5;  3'd4: return 6;
                            3'd5: return 7;  3'd6: return 8;  3'd7: return 9;  default: return 41; endcase
      `OP_LOAD:   case (f3) 3'd0: return 10; 3'd1: return 11; 3'd2: return 12;
                            3'd4: return 13; 3'd5: return 14; default: return 41; endcase
      `OP_STORE:  case (f3) 3'd0: return 15; 3'd1: return 16; 3'd2: return 17; default: return 41; endcase
      `OP_IMM:    case (f3) 3'd0: return 18; 3'd2: return 19; 3'd3: return 20; 3'd4: return 21;
                            3'd6: return 22; 3'd7: return 23; 3'd1: return 24;
                            default: return f7 ? 26 : 25; endcase
      `OP_REG:    case (f3) 3'd0: return f7 ? 28 : 27; 3'd1: return 29; 3'd2: return 30;
                            3'd3: return 31; 3'd4: return 32; 3'd5: return f7 ? 34 : 33;
                            3'd6: return 35; default: return 36; endcase
      `OP_FENCE:  return 37;
      `OP_SYSTEM: begin
                    if (i == 32'h0000_0073) return 38;
                    if (i == 32'h0010_0073) return 39;
                    if (f3 != 3'd0)         return 40;
                    return 41;
                  end
      default:    return 41;
    endcase
  endfunction

  function automatic string insn_name(input int k);
    case (k)
      0: return "lui";    1: return "auipc";  2: return "jal";    3: return "jalr";
      4: return "beq";    5: return "bne";    6: return "blt";    7: return "bge";
      8: return "bltu";   9: return "bgeu";   10: return "lb";    11: return "lh";
      12: return "lw";    13: return "lbu";   14: return "lhu";   15: return "sb";
      16: return "sh";    17: return "sw";    18: return "addi";  19: return "slti";
      20: return "sltiu"; 21: return "xori";  22: return "ori";   23: return "andi";
      24: return "slli";  25: return "srli";  26: return "srai";  27: return "add";
      28: return "sub";   29: return "sll";   30: return "slt";   31: return "sltu";
      32: return "xor";   33: return "srl";   34: return "sra";   35: return "or";
      36: return "and";   37: return "fence"; 38: return "ecall"; 39: return "ebreak";
      40: return "csr";   default: return "other";
    endcase
  endfunction

  always @(posedge clk) begin
    if (!rst) begin
      if (commit_valid) insn_cnt[insn_idx(commit_instr)]++;
      if (ex_valid) begin
        if (fwd_a == `FWD_EXMEM) fwd_exmem_rs1++;
        if (fwd_b == `FWD_EXMEM) fwd_exmem_rs2++;
        if (fwd_a == `FWD_MEMWB) fwd_memwb_rs1++;
        if (fwd_b == `FWD_MEMWB) fwd_memwb_rs2++;
        if (ex_mem_write && fwd_b != `FWD_RF) fwd_store_data++;
        if (fwd_a_overlap || fwd_b_overlap) fwd_priority++;
        if (memwb_is_load && (fwd_a == `FWD_MEMWB || fwd_b == `FWD_MEMWB)) fwd_load_data++;
        if (ex_branch && (fwd_a != `FWD_RF || fwd_b != `FWD_RF)) fwd_into_branch++;
        if (ex_jalr && fwd_a != `FWD_RF) fwd_into_jalr++;
        if (ex_branch && ex_cond_true)  branch_taken++;
        if (ex_branch && !ex_cond_true) branch_not_taken++;
        if (ex_jal)  jal_cnt++;
        if (ex_jalr) jalr_cnt++;
      end
      if (load_use_stall)      load_use_stall_cnt++;
      if (flush)               flush_cnt++;
      if (stall_flush_collide) collide_cnt++;
    end
  end

  task automatic dump(input string fname);
    int fd;
    fd = $fopen(fname, "w");
    if (fd == 0) begin
      $display("coverage: cannot open %s", fname);
      return;
    end
    $fwrite(fd, "fwd_exmem_rs1 %0d\nfwd_exmem_rs2 %0d\n", fwd_exmem_rs1, fwd_exmem_rs2);
    $fwrite(fd, "fwd_memwb_rs1 %0d\nfwd_memwb_rs2 %0d\n", fwd_memwb_rs1, fwd_memwb_rs2);
    $fwrite(fd, "fwd_store_data %0d\nfwd_priority %0d\n", fwd_store_data, fwd_priority);
    $fwrite(fd, "fwd_load_data %0d\nfwd_into_branch %0d\n", fwd_load_data, fwd_into_branch);
    $fwrite(fd, "fwd_into_jalr %0d\nload_use_stall %0d\n", fwd_into_jalr, load_use_stall_cnt);
    $fwrite(fd, "branch_taken %0d\nbranch_not_taken %0d\n", branch_taken, branch_not_taken);
    $fwrite(fd, "jal %0d\njalr %0d\nflush %0d\n", jal_cnt, jalr_cnt, flush_cnt);
    $fwrite(fd, "stall_flush_same_cycle %0d\n", collide_cnt);
    for (int k = 0; k < NINSN; k++)
      $fwrite(fd, "insn_%s %0d\n", insn_name(k), insn_cnt[k]);
    $fclose(fd);
  endtask
endmodule
