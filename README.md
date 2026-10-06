# rv32i-pipelined-core

A 5-stage pipelined **RV32I** RISC-V core in SystemVerilog. It is verified
end to end against a Python reference ISS, which is in turn cross-checked
against Spike. A single-cycle version of the core is kept as a baseline.

* All 37 RV32I base instructions. FENCE, ECALL, EBREAK and CSR\* execute as no-ops.
* IF / ID / EX / MEM / WB, with full forwarding (EX/MEM > MEM/WB > RF, including the store data), a
  1-cycle load-use interlock, and branches/jumps resolved in EX (2-cycle flush).
* Commit-log lockstep checking against the ISS on every test, immediate assertions, functional
  coverage, mutation testing, and Spike cross-checking of the ISS.
* `verilator --lint-only -Wall` is clean. Every waiver is commented in the source.

**Status (measured, see [Results](#regression-results)):** **147/147 tests pass** (directed 39/39, hazards 11/11, nopad 3/3, riscv-tests 40/40, programs 4/4, random 50/50). Zero assertion
failures and no zero-count hazard coverage bins. Every test's RTL commit log is identical to the ISS log.

---

## Contents
1. [Block diagram](#block-diagram)
2. [Microarchitecture and hazard handling](#microarchitecture-and-hazard-handling)
3. [Memory map](#memory-map)
4. [Install and run](#install-and-run)
5. [Verification strategy](#verification-strategy)
6. [Regression results](#regression-results)
7. [Coverage](#coverage)
8. [CPI: single-cycle vs pipelined](#cpi-single-cycle-vs-pipelined)
9. [Waveforms: forwarding, load-use stall, taken-branch flush](#waveforms)
10. [Synthesis](#synthesis)
11. [Known limitations](#known-limitations)
12. [Future work](#future-work)
13. [Repository layout](#repository-layout)

Also see [docs/DESIGN_DECISIONS.md](docs/DESIGN_DECISIONS.md) and [docs/BUG_LOG.md](docs/BUG_LOG.md).

---

## Block diagram

![block diagram](docs/block_diagram.svg)

```mermaid
flowchart LR
  subgraph IF
    PC[pc_reg] --> IMEM[imem 64 KiB]
    PC --> ADD4[+4]
  end
  subgraph ID
    CTRL[control + alu_control]
    RF[regfile 2R1W<br/>write-through]
    IMM[imm_gen]
    HAZ[hazard_unit]
  end
  subgraph EX
    FWD[forwarding_unit] --> MUXA[fwd mux A] & MUXB[fwd mux B]
    MUXA --> ALU
    MUXB --> ALU
    MUXA --> BR[branch_unit]
    MUXB --> BR
  end
  subgraph MEM
    LSU[lsu] --> DMEM[dmem 64 KiB]
    DMEM --> LSU
  end
  subgraph WB
    WBM[wb mux] --> COMMIT[commit port]
  end
  IMEM -->|IF/ID| CTRL & RF & IMM
  CTRL & RF & IMM -->|ID/EX| MUXA & MUXB
  ALU -->|EX/MEM| LSU
  LSU -->|MEM/WB| WBM
  WBM -->|write| RF
  ALU -. EX/MEM.result .-> MUXA & MUXB
  WBM -. MEM/WB value .-> MUXA & MUXB
  BR -. redirect + flush .-> PC
  HAZ -. stall PC, IF/ID; bubble ID/EX .-> PC
```

## Microarchitecture and hazard handling

| Stage | What happens | RTL |
|---|---|---|
| **IF** | `pc_reg` drives `imem` (combinational read). Next PC is PC+4 or the EX redirect target. | `pc_reg.sv`, `imem.sv` |
| **ID** | Decode (`control`, `alu_control`), immediates (`imm_gen`), 2 register reads (write-through), load-use detection (`hazard_unit`). Unused rs1/rs2 fields are zeroed so immediate bits never cause false hazards. | `control.sv`, `regfile.sv`, `imm_gen.sv`, `hazard_unit.sv` |
| **EX** | Operand forwarding muxes, ALU, branch compare and target (`branch_unit`), JALR target `(rs1+imm)&~1`. AUIPC uses its own PC, carried down the pipe. The result is the ALU output, or PC+4 for JAL/JALR. | `forwarding_unit.sv`, `alu.sv`, `branch_unit.sv` |
| **MEM** | `lsu` builds the byte enables and lane data for SB/SH/SW, and sign- or zero-extends LB/LH/LBU/LHU. `dmem` reads combinationally and writes at the clock edge. | `lsu.sv`, `dmem.sv` |
| **WB** | Write-back mux (ALU / load data / PC+4), register-file write, commit port. | `core_top.sv` |

The pipeline registers `if_id`, `id_ex`, `ex_mem` and `mem_wb` each carry a `valid` bit, PC,
instruction, rs1/rs2/rd, data and control all the way to WB. Each has a
`stall` (hold) and a `flush` (bubble) input. A bubble clears `valid` and every side-effecting
control bit, and bubbles never commit.

**Data hazards.** The forwarding unit implements exactly the specified priority, separately for rs1 and rs2:

```
if (EXMEM.RegWrite && EXMEM.rd!=0 && EXMEM.rd==IDEX.rs)      Fwd = 2'b10;  // youngest producer
else if (MEMWB.RegWrite && MEMWB.rd!=0 && MEMWB.rd==IDEX.rs) Fwd = 2'b01;
else                                                         Fwd = 2'b00;  // register file
```

The forwarded rs2 also feeds the store data. MEM/WB forwards the value actually written: load data, PC+4 or the
ALU result. A producer three instructions ahead is covered by the register file's write-through, with
no extra path needed.

**Load-use.** If the instruction in EX is a load whose `rd` (≠ x0) is a source register that the instruction in ID
*actually reads*, then for one cycle the PC and IF/ID hold and ID/EX takes a bubble. The consumer then picks the
load data up from MEM/WB.

**Control hazards.** Fetch always continues at PC+4. A taken branch, JAL or JALR resolves in EX, redirects the PC and
flushes IF/ID and ID/EX: a 2-cycle penalty. **Flush beats stall** when both are asserted. In this design they
cannot actually coincide, because both are triggered by the one instruction in ID/EX, which cannot be both a load and a jump.
A coverage bin confirms 0 occurrences ([DESIGN_DECISIONS §3](docs/DESIGN_DECISIONS.md#3-pipeline)).

**Performance counters** (`perf_counters.sv`): `cycles`, `instret`, `stall_cycles` (load-use) and
`flush_count` (redirects). At the end of every pipelined test the testbench checks
`cycles == instret + 4 + stalls + 2·flushes`, counting only events caused by instructions that commit.

## Memory map

| Address | Size | What |
|---|---|---|
| `0x0000_0000 – 0x0000_FFFF` | 64 KiB | `imem` and `dmem`, both loaded from the same `.hex` (`$readmemh`, word-addressed `addr[15:2]`). `dmem` is the writable copy. `.text` is at 0x0 and the entry point is 0x0. |
| `0x0000_FFF0` | | initial stack pointer (top of RAM) |
| `0x0001_0000` | MMIO | **tohost.** A store ends the test: `1` = PASS, other values = FAIL code `(n<<1)\|1` for failing check `n`. It is caught by the testbench at commit. |
| anything else | | loads read 0, stores are ignored |

Harvard memories with combinational reads. Misaligned accesses are **not supported**
(see [Known limitations](#known-limitations)).

## Install and run

**Tools:** Python 3, a RISC-V GCC (`riscv64-unknown-elf-`, `riscv64-elf-`, `riscv32-unknown-elf-` or
`riscv-none-elf-`, auto-detected or set with `RISCV_PREFIX`), Icarus Verilog ≥ 12, and optionally Verilator ≥ 5,
Spike, Yosys and nextpnr.

```bash
# Ubuntu / Debian
sudo apt install iverilog verilator gcc-riscv64-unknown-elf binutils-riscv64-unknown-elf python3 yosys
# macOS without Homebrew/Xcode: unpack the xPack riscv-none-elf-gcc and YosysHQ oss-cad-suite
# tarballs and put their bin/ directories on PATH (that is how this repo was developed).
```

Versions used for every number in this README:

```
Python 3.13.9
Icarus Verilog version 14.0 (devel) (s20260301-526-g467d830d2-dirty)
Verilator 5.053 devel rev v5.052-119-g014c9820d (mod)
riscv-none-elf-gcc (xPack GNU RISC-V Embedded GCC arm64) 15.2.0
Yosys 0.69+190 (git sha1 0e8336b4e, Release, Clang /usr/local/osxcross/target/bin/aarch64-apple-darwin25.5-clang++ 21.1.8)
"nextpnr-ecp5" -- Next Generation Place and Route (Version nextpnr-0.11.1-47-ge2fe86b3)
Spike 1.1.1-dev
```

**One command** builds every test, runs the ISS and the RTL, compares the commit logs, checks tohost, runs the lint and prints the tables:

```bash
python3 scripts/run_all.py                        # Icarus (-g2012), pipelined core, everything
python3 scripts/run_all.py --sim verilator        # Verilator instead of Icarus
python3 scripts/run_all.py --core single          # single-cycle baseline core
python3 scripts/run_all.py --filter 'hazards/'    # regex on suite/name
python3 scripts/run_all.py --filter jumps --waves # also dump build/run/.../waves.vcd
python3 scripts/run_all.py --random 1000          # more random seeds (default 50)
python3 scripts/spike_crosscheck.py               # ISS vs Spike (skipped if spike is absent)
python3 scripts/mutation_test.py                  # disable fwd / stall / flush, each must be caught
python3 scripts/cpi_compare.py                    # after running both cores
python3 scripts/synth.py                          # Yosys area + nextpnr-ecp5 fmax
```

`run_all.py` exits non-zero on any failure: a log mismatch, FAIL or TIMEOUT, an assertion failure, a
lint warning, or a zero-count hazard coverage bin on a full run.

## Verification strategy

```
             +-----------------+    same .hex    +------------------+
 test.S/.c ->| gcc + objcopy + |---------------->| model/rv32i_iss.py|--> iss.log ---+
             | hex_convert.py  |                 +------------------+               |  compare_logs.py
             +-----------------+---------------->| tb_top + core    |--> rtl.log ---+--> first mismatch
                                                 | assertions.sv    |--> ASSERTION FAILURES: n
                                                 | coverage.sv      |--> coverage.txt (summed)
                                                 +------------------+
```

1. **Reference model:** `model/rv32i_iss.py`, with the same memory map and tohost behaviour. It writes one line per retired
   instruction in the shared format: `PC=%08x INSN=%08x RD=x%02d WD=%08x[ MEM addr=%08x data=%08x mask=%x]`.
2. **Commit-log lockstep:** every test is compared line by line. `scripts/compare_logs.py` prints
   the first mismatch with 5 lines of context from each log.
3. **Independent oracles for the ISS.** The directed tests' expected values are hand-computed from the spec, and the
   upstream **riscv-tests** carry their own. On top of that, **Spike** runs every test (relinked at
   0x8000_0000) and its commit log is compared with the ISS:

   ```
   SPIKE CROSS-CHECK: 145/145 ISS commit logs identical to Spike
   directed/system                EXCLUDED  ECALL/EBREAK/CSR are no-ops here, real traps/CSRs in Spike
   nopad/nopad_upper              EXCLUDED  contains ECALL/EBREAK (no-ops here; trap to mtvec=0 in Spike)
   ```
4. **Suites** (`tests/`):
   * `directed/`: 39 tests, one per instruction plus `x0_writes` and `system`. They cover negative immediates,
     SRA/SRAI on negative values, every load/store width at every legal byte offset, large LUI/AUIPC immediates,
     and signed-vs-unsigned branch boundaries.
   * `hazards/`: 11 tests covering EX→EX and MEM→EX forwarding, EX/MEM-over-MEM/WB priority, store-data and
     store-address forwarding, load-use on rs1 and rs2 (including into branches and JALR), load→store, back-to-back
     and shadowed branches, JAL/JALR with dependent rs1 (from EX/MEM, MEM/WB and a load), x0 chains,
     and stall followed by flush.
   * `nopad/`: 3 branch-free, NOP-padded tests. They pass on the bare pipeline (`FWD_EN=STALL_EN=FLUSH_EN=0`).
   * `riscv-tests/`: the upstream rv32ui `-p-` sources (vendored), built with our own `env/riscv_test.h`.
     `fence_i` and `ma_data` are skipped (see below).
   * `programs/`: C programs (bubble sort, Fibonacci, factorial, 8×8 matrix multiply) with `crt0.S` and
     `runtime.c` (software `__mulsi3`/`__divsi3`/`__udivsi3`/`__modsi3`/`__umodsi3`). Each checks its own results.
   * `random/`: `gen_random.py` generates dependency-heavy random programs: ALU ops, loads and stores to a 1 KiB
     buffer, short forward branches, JAL, and AUIPC+JALR. 50 seeds run by default. **1000 further seeds
     (1000–1999) also passed** (`--random 1000 --seed-base 1000`: 1000/1000, 367,668 retired instructions).
5. **Assertions** (`tb/assertions.sv`, immediate asserts in `always @(posedge clk)`): A1 x0 always reads 0.
   A2/A3 PC and IF/ID are unchanged during a stall. A4 ID/EX is a clean bubble after a flush. A5 there is no dmem write without a valid
   MemWrite. A6 nothing is forwarded from a load in EX/MEM. A7 no commit PC repeats. A8 the commit PC flow is legal
   (pc+4, or the branch/JAL target). In addition, the testbench checks the cycle-accounting identity.
6. **Coverage** (`tb/coverage.sv`): per-instruction retire counts and the hazard bins, dumped per test and summed by
   `run_all.py`. Zero-count hazard bins are flagged and fail a full run.
7. **Mutation testing:** each hazard mechanism is switched off in turn, and the suites must catch it:

   ```
   FWD_EN=0    directed  killed by 39/39 tests (TIMEOUT)
   FWD_EN=0    hazards   killed by 11/11 tests (TIMEOUT)
   FWD_EN=0    failing hazard tests: branches fwd_ex_ex fwd_mem_ex fwd_priority fwd_store_data jumps load_store load_use_rs1 load_use_rs2 stall_flush x0_chain
   STALL_EN=0  directed  killed by  0/39 tests (-)
   STALL_EN=0  hazards   killed by  5/11 tests (FAIL)
   STALL_EN=0  failing hazard tests: jumps load_store load_use_rs1 load_use_rs2 stall_flush
   FLUSH_EN=0  directed  killed by 39/39 tests (FAIL)
   FLUSH_EN=0  hazards   killed by 11/11 tests (FAIL)
   FLUSH_EN=0  failing hazard tests: branches fwd_ex_ex fwd_mem_ex fwd_priority fwd_store_data jumps load_store load_use_rs1 load_use_rs2 stall_flush x0_chain
   MUTATION SUMMARY: 3/3 mutants killed
   ```
   With the stall disabled, none of the 39 directed tests fail. Their `CHECK` macro always leaves two
   instructions between a load and its use, so the load-use interlock is exercised only by the hazard
   suite, which catches the mutant in 5 tests.

**Skipped tests:**

| test | reason |
|---|---|
| `riscv-tests/rv32ui-fence_i` | needs self-modifying code and FENCE.I (Zifencei). A Harvard core with a separate instruction image cannot run it. |
| `riscv-tests/rv32ui-ma_data` | misaligned loads and stores, which are not supported |
| Spike cross-check of `directed/system`, `nopad/nopad_upper` | they contain ECALL/EBREAK/CSR, which are no-ops here but trap in Spike |

## Regression results

Output of `python3 scripts/run_all.py` (Icarus, pipelined core), pasted verbatim. CYCLES runs from reset to the
retirement of the tohost store. FLUSHES is the hardware counter, which also counts the final `j .` that follows the tohost store.

```
riscv-tests/fence_i            SKIPPED     (needs self-modifying code + FENCE.I (Harvard core, Zifencei not implemented))
riscv-tests/ma_data            SKIPPED     (misaligned loads/stores are not supported)
per suite: directed 39/39  hazards 11/11  nopad 3/3  riscv-tests 40/40  programs 4/4  random 50/50
assertion failures (all tests): 0
lint (verilator -Wall) core_top           clean
lint (verilator -Wall) core_single_cycle  clean
SUMMARY: 147/147 passed  (icarus, pipe core, 7.7s)
```

<details><summary>Full per-test table (147 tests)</summary>

```
TEST                           RESULT        CYCLES  INSTRET  STALLS  FLUSHES    CPI
directed/add                   PASS              76       56       0        9  1.357
directed/addi                  PASS              73       51       0       10  1.431
directed/and                   PASS              47       35       0        5  1.343
directed/andi                  PASS              47       33       0        6  1.424
directed/auipc                 PASS              63       45       0        8  1.400
directed/beq                   PASS              92       60       0       15  1.533
directed/bge                   PASS              74       50       0       11  1.480
directed/bgeu                  PASS              61       41       0        9  1.488
directed/blt                   PASS              82       56       0       12  1.464
directed/bltu                  PASS              69       47       0       10  1.468
directed/bne                   PASS              86       54       0       15  1.593
directed/jal                   PASS              67       37       0       14  1.811
directed/jalr                  PASS              73       45       0       13  1.622
directed/lb                    PASS              81       53       0       13  1.528
directed/lbu                   PASS              69       45       0       11  1.533
directed/lh                    PASS              77       53       0       11  1.453
directed/lhu                   PASS              63       43       0        9  1.465
directed/lui                   PASS              52       34       0        8  1.529
directed/lw                    PASS              67       47       0        9  1.426
directed/or                    PASS              47       35       0        5  1.343
directed/ori                   PASS              40       28       0        5  1.429
directed/sb                    PASS             104       78       0       12  1.333
directed/sh                    PASS              86       64       0       10  1.344
directed/sll                   PASS              77       57       0        9  1.351
directed/slli                  PASS              53       37       0        7  1.432
directed/slt                   PASS              90       66       0       11  1.364
directed/slti                  PASS              66       46       0        9  1.435
directed/sltiu                 PASS              73       51       0       10  1.431
directed/sltu                  PASS              74       54       0        9  1.370
directed/sra                   PASS              85       63       0       10  1.349
directed/srai                  PASS              83       59       0       11  1.407
directed/srl                   PASS              59       43       0        7  1.372
directed/srli                  PASS              53       37       0        7  1.432
directed/sub                   PASS              76       56       0        9  1.357
directed/sw                    PASS              78       58       0        9  1.345
directed/system                PASS              33       23       0        4  1.435
directed/x0_writes             PASS              94       64       0       14  1.469
directed/xor                   PASS              57       43       0        6  1.326
directed/xori                  PASS              40       28       0        5  1.429
hazards/branches               PASS             235      145       0       44  1.621
hazards/fwd_ex_ex              PASS              83       59       0       11  1.407
hazards/fwd_mem_ex             PASS              51       37       0        6  1.378
hazards/fwd_priority           PASS              48       34       0        6  1.412
hazards/fwd_store_data         PASS              77       57       0        9  1.351
hazards/jumps                  PASS             120       67       1       25  1.791
hazards/load_store             PASS              78       54       6        8  1.444
hazards/load_use_rs1           PASS              71       45       6        9  1.578
hazards/load_use_rs2           PASS              63       40       5        8  1.575
hazards/stall_flush            PASS              91       52       7       15  1.750
hazards/x0_chain               PASS              80       54       0       12  1.481
nopad/nopad_alu                PASS              61       57       0        0  1.070
nopad/nopad_mem                PASS              54       50       0        0  1.080
nopad/nopad_upper              PASS              27       23       0        0  1.174
riscv-tests/add                PASS             465      429       0       17  1.084
riscv-tests/addi               PASS             224      206       0        8  1.087
riscv-tests/and                PASS             485      449       0       17  1.080
riscv-tests/andi               PASS             180      162       0        8  1.111
riscv-tests/auipc              PASS              32       22       0        4  1.455
riscv-tests/beq                PASS             313      255       0       28  1.227
riscv-tests/bge                PASS             349      273       0       37  1.278
riscv-tests/bgeu               PASS             374      298       0       37  1.255
riscv-tests/blt                PASS             313      255       0       28  1.227
riscv-tests/bltu               PASS             338      280       0       28  1.207
riscv-tests/bne                PASS             317      255       0       30  1.243
riscv-tests/jal                PASS              29       19       0        4  1.526
riscv-tests/jalr               PASS             109       79       0       14  1.380
riscv-tests/lb                 PASS             237      217       2        8  1.092
riscv-tests/lbu                PASS             237      217       2        8  1.092
riscv-tests/ld_st              PASS            1077      927     144        2  1.162
riscv-tests/lh                 PASS             253      233       2        8  1.086
riscv-tests/lhu                PASS             262      242       2        8  1.083
riscv-tests/lui                PASS              35       29       0        2  1.207
riscv-tests/lw                 PASS             267      247       2        8  1.081
riscv-tests/or                 PASS             488      452       0       17  1.080
riscv-tests/ori                PASS             187      169       0        8  1.107
riscv-tests/sb                 PASS             464      418       0       22  1.110
riscv-tests/sh                 PASS             517      471       0       22  1.098
riscv-tests/simple             PASS               9        5       0        1  1.800
riscv-tests/sll                PASS             493      457       0       17  1.079
riscv-tests/slli               PASS             223      205       0        8  1.088
riscv-tests/slt                PASS             459      423       0       17  1.085
riscv-tests/slti               PASS             219      201       0        8  1.090
riscv-tests/sltiu              PASS             219      201       0        8  1.090
riscv-tests/sltu               PASS             459      423       0       17  1.085
riscv-tests/sra                PASS             512      476       0       17  1.076
riscv-tests/srai               PASS             238      220       0        8  1.082
riscv-tests/srl                PASS             506      470       0       17  1.077
riscv-tests/srli               PASS             232      214       0        8  1.084
riscv-tests/st_ld              PASS             453      447       0        2  1.013
riscv-tests/sub                PASS             457      421       0       17  1.086
riscv-tests/sw                 PASS             524      478       0       22  1.096
riscv-tests/xor                PASS             487      451       0       17  1.080
riscv-tests/xori               PASS             189      171       0        8  1.105
programs/bubble_sort           PASS            5650     3658     468      761  1.545
programs/factorial             PASS            7110     5175      13      960  1.374
programs/fibonacci             PASS          146236   122930       0    11652  1.190
programs/matmul                PASS          108168    82458       0    12854  1.312
random/rand_0001               PASS             473      385      10       38  1.229
random/rand_0002               PASS             461      372      13       37  1.239
random/rand_0003               PASS             445      355      12       38  1.254
random/rand_0004               PASS             451      374      19       28  1.206
random/rand_0005               PASS             449      373      16       29  1.204
random/rand_0006               PASS             463      370      17       37  1.251
random/rand_0007               PASS             469      380       5       41  1.234
random/rand_0008               PASS             452      366      14       35  1.235
random/rand_0009               PASS             439      363      12       31  1.209
random/rand_0010               PASS             436      363      11       30  1.201
random/rand_0011               PASS             455      354      13       43  1.285
random/rand_0012               PASS             443      363      12       33  1.220
random/rand_0013               PASS             460      370       8       40  1.243
random/rand_0014               PASS             445      358      11       37  1.243
random/rand_0015               PASS             426      360       6       29  1.183
random/rand_0016               PASS             452      381       7       31  1.186
random/rand_0017               PASS             430      347      13       34  1.239
random/rand_0018               PASS             442      356      20       32  1.242
random/rand_0019               PASS             442      365      15       30  1.211
random/rand_0020               PASS             485      376      17       45  1.290
random/rand_0021               PASS             427      351      12       31  1.217
random/rand_0022               PASS             468      365      17       42  1.282
random/rand_0023               PASS             445      357      18       34  1.246
random/rand_0024               PASS             433      366      17       24  1.183
random/rand_0025               PASS             461      387      18       27  1.191
random/rand_0026               PASS             459      369      16       36  1.244
random/rand_0027               PASS             458      370      24       31  1.238
random/rand_0028               PASS             421      354      13       26  1.189
random/rand_0029               PASS             438      356      16       32  1.230
random/rand_0030               PASS             463      378      11       36  1.225
random/rand_0031               PASS             443      370      13       29  1.197
random/rand_0032               PASS             460      371      21       33  1.240
random/rand_0033               PASS             450      368      20       30  1.223
random/rand_0034               PASS             442      364       8       34  1.214
random/rand_0035               PASS             461      364      19       38  1.266
random/rand_0036               PASS             424      355       9       29  1.194
random/rand_0037               PASS             462      375      15       35  1.232
random/rand_0038               PASS             455      369      12       36  1.233
random/rand_0039               PASS             455      362      11       40  1.257
random/rand_0040               PASS             449      366      17       32  1.227
random/rand_0041               PASS             461      368       9       41  1.253
random/rand_0042               PASS             459      365      14       39  1.258
random/rand_0043               PASS             466      374      14       38  1.246
random/rand_0044               PASS             465      373      10       40  1.247
random/rand_0045               PASS             456      362      18       37  1.260
random/rand_0046               PASS             468      370      14       41  1.265
random/rand_0047               PASS             423      347      14       30  1.219
random/rand_0048               PASS             455      356      11       43  1.278
random/rand_0049               PASS             442      358      16       33  1.235
random/rand_0050               PASS             433      357      12       31  1.213
riscv-tests/fence_i            SKIPPED     (needs self-modifying code + FENCE.I (Harvard core, Zifencei not implemented))
riscv-tests/ma_data            SKIPPED     (misaligned loads/stores are not supported)

per suite: directed 39/39  hazards 11/11  nopad 3/3  riscv-tests 40/40  programs 4/4  random 50/50
assertion failures (all tests): 0
lint (verilator -Wall) core_top           clean
lint (verilator -Wall) core_single_cycle  clean

SUMMARY: 147/147 passed  (icarus, pipe core, 7.7s)
```
</details>

The same 147 tests under Verilator and on the single-cycle core:

```
per suite: directed 39/39  hazards 11/11  nopad 3/3  riscv-tests 40/40  programs 4/4  random 50/50
assertion failures (all tests): 0
SUMMARY: 147/147 passed  (verilator, pipe core, 5.4s)
per suite: directed 39/39  hazards 11/11  nopad 3/3  riscv-tests 40/40  programs 4/4  random 50/50
assertion failures (all tests): 0
SUMMARY: 147/147 passed  (icarus, single core, 8.6s)
```

## Coverage

Coverage summed over the full pipelined regression (from the same run):

```
FUNCTIONAL COVERAGE (summed over 147 tests)
  hazard / control bins:
    fwd_exmem_rs1               37243
    fwd_exmem_rs2                6513
    fwd_memwb_rs1               20667
    fwd_memwb_rs2               11930
    fwd_store_data               1322
    fwd_priority                 3766
    fwd_load_data                1910
    fwd_into_branch              8590
    fwd_into_jalr                5803
    load_use_stall               1350
    branch_taken                17027
    branch_not_taken             9708
    jal                           881
    jalr                        11130
    flush                       29038
  retired instructions per opcode:
    add         19839     addi        58573     and         10373     andi         5949  
    auipc        6568     beq          1960     bge          4965     bgeu          468  
    blt           343     bltu          542     bne         18457     csr             3  
    ebreak          2     ecall           2     fence          43     jal           737  
    jalr        11130     lb            671     lbu           612     lh            653  
    lhu           627     lui          2112     lw          24610     or            741  
    ori           494     other           0     sb           1000     sh            953  
    sll           678     slli        20484     slt           527     slti          488  
    sltiu         526     sltu          500     sra           477     srai        10367  
    srl           763     srli        10277     sub          5722     sw          22836  
    xor           477     xori          466  
  other:
    stall_flush_same_cycle          0
```

Bins are sampled on the valid instruction in EX, so each dynamic instruction counts once. `fwd_priority`
counts cases where EX/MEM and MEM/WB both held a matching producer, so the priority rule mattered. `fwd_load_data`
counts load data forwarded from MEM/WB. `stall_flush_same_cycle` is structurally impossible (see above) and reads 0.
JAL and JALR in the hazard bins count instructions that reached EX, so they include the final `j .` loops, which never retire.

## CPI: single-cycle vs pipelined

The same binaries run on both cores (`scripts/cpi_compare.py`). The single-cycle core is tagged `v0.1-single-cycle`;
its regression output is saved in `docs/results/`.

```
PROGRAM                   INSTRET    SC_CYC  PIPE_CYC  SC_CPI   P_CPI   STALLS  FLUSHES
programs/bubble_sort         3658      3658      5650   1.000   1.545      468      761
programs/factorial           5175      5175      7110   1.000   1.374       13      960
programs/fibonacci         122930    122930    146236   1.000   1.190        0    11652
programs/matmul             82458     82458    108168   1.000   1.312        0    12854
```

CPI alone favours the single-cycle core, which is 1.000 by construction. The pipeline pays off in clock frequency.
With the post-route fmax measured on ECP5 below (31.55 MHz single-cycle vs 52.18 MHz pipelined,
same memories and flow), execution time = cycles / fmax:

| program | single-cycle | pipelined | speedup |
|---|---|---|---|
| bubble_sort | 3658 cyc / 31.55 MHz = 115.9 µs | 5650 cyc / 52.18 MHz = 108.3 µs | **1.07×** |
| factorial | 5175 cyc / 31.55 MHz = 164.0 µs | 7110 cyc / 52.18 MHz = 136.3 µs | **1.20×** |
| fibonacci | 122930 cyc / 31.55 MHz = 3896.4 µs | 146236 cyc / 52.18 MHz = 2802.5 µs | **1.39×** |
| matmul | 82458 cyc / 31.55 MHz = 2613.6 µs | 108168 cyc / 52.18 MHz = 2073.0 µs | **1.26×** |

Pipelined CPI per suite (sum of cycles / sum of instret):

| suite | cycles | instret | stalls | flushes | CPI |
|---|---|---|---|---|---|
| directed | 2687 | 1875 | 0 | 367 | 1.433 |
| hazards | 997 | 644 | 25 | 153 | 1.548 |
| nopad | 142 | 130 | 0 | 0 | 1.092 |
| riscv-tests | 13231 | 11867 | 154 | 565 | 1.115 |
| programs | 267164 | 214221 | 481 | 26227 | 1.247 |
| random | 22520 | 18278 | 690 | 1726 | 1.232 |

Branch-heavy code (bubble sort's inner loop, the directed tests' `CHECK` macro) suffers most from the 2-cycle
taken-branch penalty. Load-use stalls are rare in compiled code (0 in fibonacci and matmul).

## Waveforms

Three cases from real VCDs (`--waves`), decoded by `scripts/pipeview.py`. The cycle numbers are the value of the core's
`cycles` performance counter, and signals are sampled at the falling edge. The SVG timing diagrams are in
[`docs/waveforms/`](docs/waveforms/).

### 1. Forwarding: `hazards/fwd_ex_ex`

![forwarding](docs/waveforms/fwd_ex_ex_fwd.svg)

```
cycle | IF                       | ID                       | EX                       | MEM                      | WB                       | events
-----------------------------------------------------------------------------------------------------------------------------------------------------
    1 | 0004 addi x10,x0,5       | 0000 addi x3,x0,0        | (bubble)                 | (bubble)                 | (bubble)                 | 
    2 | 0008 addi x11,x0,7       | 0004 addi x10,x0,5       | 0000 addi x3,x0,0        | (bubble)                 | (bubble)                 | 
    3 | 000c add x12,x10,x11     | 0008 addi x11,x0,7       | 0004 addi x10,x0,5       | 0000 addi x3,x0,0        | (bubble)                 | 
    4 | 0010 add x13,x12,x12     | 000c add x12,x10,x11     | 0008 addi x11,x0,7       | 0004 addi x10,x0,5       | 0000 addi x3,x0,0        | commit 0000
    5 | 0014 sub x14,x13,x10     | 0010 add x13,x12,x12     | 000c add x12,x10,x11     | 0008 addi x11,x0,7       | 0004 addi x10,x0,5       | rs1<-MEM/WB(00000005); rs2<-EX/MEM(00000007); commit 0004
    6 | 0018 sub x15,x10,x14     | 0014 sub x14,x13,x10     | 0010 add x13,x12,x12     | 000c add x12,x10,x11     | 0008 addi x11,x0,7       | rs1<-EX/MEM(0000000c); rs2<-EX/MEM(0000000c); commit 0008
    7 | 001c xor x16,x15,x14     | 0018 sub x15,x10,x14     | 0014 sub x14,x13,x10     | 0010 add x13,x12,x12     | 000c add x12,x10,x11     | rs1<-EX/MEM(00000018); commit 000c
    8 | 0020 addi x3,x0,2        | 001c xor x16,x15,x14     | 0018 sub x15,x10,x14     | 0014 sub x14,x13,x10     | 0010 add x13,x12,x12     | rs2<-EX/MEM(00000013); commit 0010
    9 | 0024 addi x31,x0,12      | 0020 addi x3,x0,2        | 001c xor x16,x15,x14     | 0018 sub x15,x10,x14     | 0014 sub x14,x13,x10     | rs1<-EX/MEM(fffffff2); rs2<-MEM/WB(00000013); commit 0014
   10 | 0028 beq x12,x31,30      | 0024 addi x31,x0,12      | 0020 addi x3,x0,2        | 001c xor x16,x15,x14     | 0018 sub x15,x10,x14     | commit 0018
```

* **Cycle 5:** `add x12,x10,x11` (0x0c) is in EX. **rs2 = x11 comes from EX/MEM** (value 7, produced by
  `addi x11` at 0x08, which is in MEM). **rs1 = x10 comes from MEM/WB** (value 5, `addi x10` at 0x04, in WB). This
  exercises both forwarding paths in the same cycle.
* **Cycle 6:** `add x13,x12,x12` takes *both* operands from EX/MEM (0x0000000c).
* There are no stalls or bubbles: one instruction commits every cycle from cycle 4 on.

### 2. Load-use stall: `hazards/load_use_rs1`

![load-use stall](docs/waveforms/load_use_rs1_stall.svg)

```
cycle | IF                       | ID                       | EX                       | MEM                      | WB                       | events
-----------------------------------------------------------------------------------------------------------------------------------------------------
    1 | 0004 auipc x8,0x0        | 0000 addi x3,x0,0        | (bubble)                 | (bubble)                 | (bubble)                 | 
    2 | 0008 addi x8,x8,236      | 0004 auipc x8,0x0        | 0000 addi x3,x0,0        | (bubble)                 | (bubble)                 | 
    3 | 000c lw x11,0(x8)        | 0008 addi x8,x8,236      | 0004 auipc x8,0x0        | 0000 addi x3,x0,0        | (bubble)                 | 
    4 | 0010 addi x12,x11,1      | 000c lw x11,0(x8)        | 0008 addi x8,x8,236      | 0004 auipc x8,0x0        | 0000 addi x3,x0,0        | rs1<-EX/MEM(00000004); commit 0000
    5 | 0014 addi x3,x0,2        | 0010 addi x12,x11,1      | 000c lw x11,0(x8)        | 0008 addi x8,x8,236      | 0004 auipc x8,0x0        | rs1<-EX/MEM(000000f0); LOAD-USE STALL (hold PC, IF/ID; bubble->ID/EX); commit 0004
    6 | 0014 addi x3,x0,2        | 0010 addi x12,x11,1      | (bubble)                 | 000c lw x11,0(x8)        | 0008 addi x8,x8,236      | commit 0008
    7 | 0018 addi x31,x0,42      | 0014 addi x3,x0,2        | 0010 addi x12,x11,1      | (bubble)                 | 000c lw x11,0(x8)        | rs1<-MEM/WB(00000029); commit 000c
    8 | 001c beq x12,x31,24      | 0018 addi x31,x0,42      | 0014 addi x3,x0,2        | 0010 addi x12,x11,1      | (bubble)                 | 
    9 | 0020 jal x0,d4           | 001c beq x12,x31,24      | 0018 addi x31,x0,42      | 0014 addi x3,x0,2        | 0010 addi x12,x11,1      | commit 0010
   10 | 0024 lw x13,4(x8)        | 0020 jal x0,d4           | 001c beq x12,x31,24      | 0018 addi x31,x0,42      | 0014 addi x3,x0,2        | rs2<-EX/MEM(0000002a); REDIRECT->0024, flush IF/ID+ID/EX; commit 0014
```

* **Cycle 5:** `lw x11,0(x8)` (0x0c) is in EX and `addi x12,x11,1` (0x10) is in ID, so the hazard unit asserts the stall.
  (In the same cycle the `lw` itself gets its base x8 forwarded from EX/MEM.)
* **Cycle 6:** PC (0x14) and IF/ID (0x10) are unchanged, and **a bubble occupies EX**.
* **Cycle 7:** the `addi` is in EX and receives **x11 = 0x29 from MEM/WB** (the load data). The bubble reaches WB in
  cycle 8, which is the only cycle without a commit. The stall cost exactly 1 cycle.

### 3. Taken-branch flush: `hazards/branches`

![taken-branch flush](docs/waveforms/branches_flush.svg)

```
cycle | IF                       | ID                       | EX                       | MEM                      | WB                       | events
-----------------------------------------------------------------------------------------------------------------------------------------------------
    1 | 0004 addi x25,x0,0       | 0000 addi x3,x0,0        | (bubble)                 | (bubble)                 | (bubble)                 | 
    2 | 0008 addi x10,x0,1       | 0004 addi x25,x0,0       | 0000 addi x3,x0,0        | (bubble)                 | (bubble)                 | 
    3 | 000c beq x10,x10,18      | 0008 addi x10,x0,1       | 0004 addi x25,x0,0       | 0000 addi x3,x0,0        | (bubble)                 | 
    4 | 0010 addi x25,x25,1      | 000c beq x10,x10,18      | 0008 addi x10,x0,1       | 0004 addi x25,x0,0       | 0000 addi x3,x0,0        | commit 0000
    5 | 0014 addi x25,x25,1      | 0010 addi x25,x25,1      | 000c beq x10,x10,18      | 0008 addi x10,x0,1       | 0004 addi x25,x0,0       | rs1<-EX/MEM(00000001); rs2<-EX/MEM(00000001); REDIRECT->0018, flush IF/ID+ID/EX; commit 0004
    6 | 0018 addi x3,x0,2        | (bubble)                 | (bubble)                 | 000c beq x10,x10,18      | 0008 addi x10,x0,1       | commit 0008
    7 | 001c addi x31,x0,0       | 0018 addi x3,x0,2        | (bubble)                 | (bubble)                 | 000c beq x10,x10,18      | commit 000c
    8 | 0020 beq x25,x31,28      | 001c addi x31,x0,0       | 0018 addi x3,x0,2        | (bubble)                 | (bubble)                 | 
    9 | 0024 jal x0,10c          | 0020 beq x25,x31,28      | 001c addi x31,x0,0       | 0018 addi x3,x0,2        | (bubble)                 | 
   10 | 0028 beq x0,x0,30        | 0024 jal x0,10c          | 0020 beq x25,x31,28      | 001c addi x31,x0,0       | 0018 addi x3,x0,2        | rs2<-EX/MEM(00000000); REDIRECT->0028, flush IF/ID+ID/EX; commit 0018
```

* **Cycle 5:** `beq x10,x10,+12` (0x0c) is in EX. Both operands are forwarded from EX/MEM, the branch is taken and
  `ex_redirect` sends the PC to **0x18**. The two wrong-path instructions, `addi x25,x25,1` at 0x10 (ID) and
  0x14 (IF), are flushed.
* **Cycle 6:** the target 0x18 is fetched and ID and EX hold bubbles. The bubbles reach WB in **cycles 8 and 9**,
  where no instruction commits: the 2-cycle taken-branch penalty. x25 (the shadow counter) stays 0.
* **Cycle 10:** the next `beq x25,x31` (0x20) also redirects. Its rs2 comes from EX/MEM.

## Synthesis

`python3 scripts/synth.py` (Yosys 0.69, nextpnr-ecp5). The output is pasted verbatim:

```
Yosys Yosys 0.69+190 (git sha1 0e8336b4e, Release, Clang /usr/local/osxcross/target/bin/aarch64-apple-darwin25.5-clang++ 21.1.8)

Core logic only (imem/dmem blackboxed):
  core_top           generic  logic gates=3625  MUX2=2194  flip-flops=1726
  core_top           ice40    SB_LUT4=1552  SB_DFF*=704  SB_CARRY=333
  core_top           ecp5     LUT4=2035  TRELLIS_FF=732  CCU2C=173  DPR16X4(LUTRAM)=32  L6MUX21/PFUMX=943
  core_single_cycle  generic  logic gates=5206  MUX2=1334  flip-flops=1152
  core_single_cycle  ice40    SB_LUT4=3034  SB_DFF*=1088  SB_CARRY=245
  core_single_cycle  ecp5     LUT4=1560  TRELLIS_FF=96  CCU2C=127  DPR16X4(LUTRAM)=32  L6MUX21/PFUMX=603

ECP5 LFE5U-85F CABGA381, nextpnr-ecp5 --seed 1, 256-word imem/dmem, syn/syn_top.sv:
  core_top (pipelined)   fmax = 52.18 MHz   TRELLIS_FF 744/83640  TRELLIS_COMB 2672/83640  TRELLIS_RAMW 32/10455
  core_single_cycle      fmax = 31.55 MHz   TRELLIS_FF 104/83640  TRELLIS_COMB 4066/83640  TRELLIS_RAMW 160/10455
```

How to read it:
* **Area** is the core logic only: `imem` and `dmem` are blackboxes. The pipelined core's register
  file maps to iCE40 block RAM (4× SB_RAM40_4K), because Yosys absorbs the ID/EX operand registers into the RAM's synchronous
  read port. The single-cycle core reads its register file combinationally with no register after it, so its 992 bits stay in
  flip-flops on iCE40 (1088 DFFs).
* **fmax** is post-route on an LFE5U-85F (default speed grade, `--seed 1`, one run). It wraps each core in
  `syn/syn_top.sv` with **256-word** imem and dmem (two 64 KiB asynchronous-read memories would need 1 Mbit of distributed RAM, more than the device has), and folds the
  outputs into 8 registered pins. The pipelined critical path runs from the imem block-RAM output (the IF/ID
  instruction) through decode and the register-file read and write-through mux into the ID/EX operand register
  (8.4 ns logic + 10.8 ns routing). The single-cycle path runs from imem through the whole datapath into the register-file write
  port (13.0 ns + 18.7 ns).
* These numbers depend on the memory configuration and the seed. They are a like-for-like comparison of the two
  cores, not a statement about a real SoC.

## Known limitations

* **Misaligned loads and stores are not supported.** The RTL silently uses the aligned lanes and the ISS stops with
  `MISALIGNED`. There is no misaligned-access trap.
* **No traps, interrupts, CSRs or privilege modes.** ECALL, EBREAK, FENCE and CSR\* are no-ops, and illegal
  instructions are not detected (unknown opcodes behave as NOPs).
* **No FENCE.I and no self-modifying code:** stores do not update `imem`.
* **The memories are idealised**: combinational read, single-cycle access, 64 KiB each, in simulation.
  An FPGA or ASIC implementation needs synchronous memories, which means another fetch stage or a registered read.
* **Static not-taken prediction** with a 2-cycle penalty on every taken branch and jump.
* The register file is not reset; it powers up as zero.

## Future work

* **M extension** (MUL/DIV): a multi-cycle divider with a stall interface, replacing `runtime.c`.
* **Branch prediction:** a BTB plus a 2-bit BHT, with prediction-checking in EX, to cut the 2-cycle taken penalty that
  dominates CPI here.
* **Resolve branches in ID**, with a comparator and forwarding into ID, for a 1-cycle penalty at the cost of a longer ID path.
* **Caches and a bus** (AXI-Lite or Wishbone) with synchronous memories and stall-on-miss, plus a real memory-mapped UART and timer.
* **Zicsr and machine-mode traps**, so that `ma_data`, ECALL and illegal instructions can be handled per the spec.
* **UVM / cocotb environment** with constrained-random stimulus, covergroups and a scoreboard driven by the same ISS.
* Formal checks (SymbiYosys) of the forwarding and hazard invariants that the assertions currently test only in simulation.

## Repository layout

```
rv32i-pipelined-core/
├── rtl/               core_top, if_id/id_ex/ex_mem/mem_wb regs, forwarding_unit, hazard_unit, alu, alu_control,
│                      branch_unit, control, imm_gen, regfile, lsu, imem, dmem, pc_reg, perf_counters
│   └── single_cycle/  core_single_cycle (v0.1 baseline)
├── tb/                tb_top.sv, assertions.sv, coverage.sv
├── model/             rv32i_iss.py (reference ISS)
├── scripts/           run_all.py, compare_logs.py, hex_convert.py, toolchain.py, spike_crosscheck.py,
│                      mutation_test.py, cpi_compare.py, pipeview.py, synth.py
├── syn/               syn_top.sv (FPGA timing wrapper)
├── tests/             common/ (link.ld, test.h), directed/, hazards/, nopad/, riscv-tests/, programs/, random/
└── docs/              DESIGN_DECISIONS.md, BUG_LOG.md, block_diagram.svg, waveforms/, results/
```

Git tags: `v0.1-single-cycle` (single-cycle core, 83/83 tests at the time), `v1.0` (this release).
