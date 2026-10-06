# Bug log

Every real bug hit while bringing up the model, testbench and RTL, in the
order found.  "Exposed by" says how it surfaced. Where the commit-log diff
was the detector, the first-mismatch report from `scripts/compare_logs.py`
is quoted.

---

## BUG-001: Single-cycle core hangs at time 0 (combinational loop through regfile bypass)

* **Phase:** 2 (single-cycle core bring-up)
* **Symptom:** the first single-cycle regression made no progress. Even
  `vvp ... +timeout=2000` never returned, and the commit log stayed empty.
  The testbench timeout never fired, which means simulated time was not
  advancing.
* **Exposed by:** not by a commit-log diff, since there was no log. The
  stuck simulation with an empty log pointed to a zero-delay
  (delta-cycle) loop instead of a functional error.
* **Root cause:** `regfile` has a write-through bypass
  (`rdata = (we && waddr==raddr) ? wdata : regs[raddr]`), which the
  pipeline needs so that WB and ID can share a cycle. In the single-cycle
  core the writer and the reader are the *same* instruction, so for
  `addi x3, x3, 1` the path rdata1 → ALU → wb_data → wdata → rdata1 is
  a combinational loop that Icarus evaluates forever. It is not just a
  simulator artefact: the hardware would be a real loop as well.
* **Fix:** added `parameter bit WRITE_THROUGH = 1` to `regfile`, and
  `core_single_cycle` instantiates it with `WRITE_THROUGH(1'b0)`. Also
  added a per-simulation wall-clock timeout to `run_all.py` (result
  `SIM_HANG`), so a future delta loop cannot stall the regression.

---

## BUG-002: Testbench cycle-accounting check off by 2 (testbench bug, not RTL)

* **Phase:** 4 (first pipelined run with forwarding, stalls and flushes enabled)
* **Symptom:** every directed and hazard test reported `ASSERT_FAIL` with
  exactly one failure, for example
  `ASSERT FAIL: cycle accounting cycles=76 expected=78` (directed/add,
  9 flushes) and `cycles=120 expected=122` (hazards/jumps, 25 flushes).
  The difference was always 2, whatever the flush count.
* **Exposed by:** the commit logs were **identical** to the ISS. The
  failure came from the end-of-test identity
  `cycles == instret + 4 + stalls + 2*flushes`, so the architectural
  behaviour was correct and the bookkeeping was wrong.
* **Root cause:** every test ends with `sw t0, tohost` followed by a
  `j .` self-loop. That jump reaches EX (and redirects) one cycle before
  the store commits, so the *hardware* flush counter correctly counts it.
  Its two bubbles never precede a committed instruction, though, so the
  identity over-predicts by 2. The check was attributing events to
  instructions that never retire.
* **Fix:** the testbench now counts only stall/flush events whose causing
  instruction commits. EX/MEM and MEM/WB never stall, so the instruction
  in EX at cycle t commits at t+2. The EX-stage `redirect`/`stall`
  signals are delayed two cycles and sampled together with the commit port.
  The hardware counters are unchanged. They report every redirect that
  happened, which is what a perf counter should do, and the README notes
  that the final `j .` is included in FLUSHES.

---

## BUG-003: Verilator build fails: comment parsed as a pragma

* **Phase:** 5 (first full regression with `--sim verilator`)
* **Symptom:** `%Error-BADVLTPRAGMA: rtl/rv32i_defs.svh:3:1: Unknown verilator comment: '/*verilator and Yosys.*/'`.
  Icarus had compiled the same file without complaint.
* **Exposed by:** the Verilator build, before any simulation ran.
* **Root cause:** the header comment wrapped so that a line began with
  `// Verilator and Yosys.`. Verilator treats a comment that starts with the
  word `verilator` as a metacomment, and this one was not a valid directive.
* **Fix:** reworded the comment. `grep -rn "^\s*//\s*[Vv]erilator" rtl tb` is now
  clean.

## BUG-004: Synthesis run never finishes (memories not blackboxed)

* **Phase:** 8 (Yosys)
* **Symptom:** the first `synth -top core_top` area run was still going after
  several minutes. Its log had reached 354,101 lines and was extracting gate
  netlists for ``$paramod\dmem\WORDS=...16384``.
* **Exposed by:** the runtime and the log contents.
* **Root cause:** `scripts/synth.py` ran `hierarchy -top core_top; blackbox imem dmem`.
  `hierarchy` had already created the parameterised copies
  (`$paramod\imem\WORDS=16384`, ...), and `blackbox imem dmem` only matched
  the unused originals. Yosys was therefore building two 64 KiB memories out
  of flip-flops.
* **Fix:** run `blackbox imem dmem` *before* `hierarchy`. Each area run now
  takes seconds.

## BUG-005: Spike cross-check hangs on a test containing ECALL

* **Phase:** 5 (Spike cross-check)
* **Symptom:** `nopad/nopad_upper` reported `SPIKE_TIMEOUT` after the 600 s
  limit. Its raw Spike log stopped right after the `fence`.
* **Exposed by:** the cross-check's per-test timeout.
* **Root cause:** the test contains ECALL and EBREAK, which are deliberate
  no-ops in this core and the ISS. In Spike they trap to `mtvec = 0`, which
  is the debug-module region, and Spike never reaches tohost.
  `directed/system` had already been excluded for this reason; `nopad_upper`
  had been missed.
* **Fix:** added `nopad/nopad_upper` to the exclusion list, with the reason,
  and cut the Spike timeout to 60 s. Result: 145/145 identical.

## BUG-006: run_all.py crashes while printing coverage

* **Phase:** 2
* **Symptom:** `AttributeError: 'str' object has no attribute 'append'` in
  `coverage_table()`, after every test had already passed.
* **Root cause:** `lines, zero = ["", "FUNCTIONAL COVERAGE ..."]` unpacked a
  two-element list into two strings, instead of creating a list and an
  empty list.
* **Fix:** separate assignments.

## Test and infrastructure mistakes caught by review before they ran

The self-checking tests have hand-computed expected values. Wrong
expectations would show up as an ISS FAIL; these were found by re-reading
the tests before the first ISS run:

| where | mistake | fix |
|---|---|---|
| `directed/lbu.S` | `lbu -9(s1)` with s1 = W3 addresses W0+3, not "W1 byte 1" | offset −7 |
| `hazards/fwd_ex_ex.S` | expected 0x7d for the 10-op chain; working it through gives 1,2,8,5,−5,−3,^0x55 = 0x…a8, &0x7f = 0x28, \|5 = **0x2d** | 0x2d |
| `hazards/load_store.S` | an unfinished placeholder expression as the expected value | 0xdead00ef |
| `directed/system.S` | `.insn` operands: CSR 0xC00 overflows simm12; `csrrwi` needs `rs1` written as a register | −1024, `x7` |
| `tests/nopad/*` | `li`/`la` expand to `lui` + dependent `addi`, which is not hazard-free on the bare pipeline | `LI`/`LA` macros with NOP padding |
| `syn/syn_top.sv` | output XOR-fold written with non-blocking `<=` inside a loop, which keeps only the last slice | combinational fold, then register |

## What a real commit-log mismatch looks like

No functional RTL bug in the pipeline ever reached a commit-log mismatch.
The pipeline was brought up with forwarding, stalls and flushes already
designed, and both the ISS and the RTL passed riscv-tests and the Spike
cross-check. To show that the diff is an effective detector, here is the
actual `compare_logs.py` report from the mutation run with the load-use
interlock disabled (`STALL_EN=0`), on `hazards/load_use_rs1`:

```
first mismatch at retired instruction #4 (line 5)
--- ISS ---
        3: PC=0000000c INSN=00042583 RD=x11 WD=00000029     lw   x11,0(x8)
>>      4: PC=00000010 INSN=00158613 RD=x12 WD=0000002a     addi x12,x11,1
--- RTL ---
        3: PC=0000000c INSN=00042583 RD=x11 WD=00000029
>>      4: PC=00000010 INSN=00158613 RD=x12 WD=000000f1
differing fields (ISS vs RTL): WD=0000002a != WD=000000f1
```

Without the stall, the `addi` sits in EX while the `lw` is in MEM. The
forwarding unit forwards EX/MEM.result, which for a load is the **address**
(0xf0) rather than the data, so x12 = 0xf1. That is exactly the hazard the
interlock (and assertion A6) guards against.
