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
