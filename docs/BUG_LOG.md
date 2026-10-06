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
