#!/usr/bin/env python3
"""spike_crosscheck.py - cross-check the Python ISS against Spike.

Spike cannot place RAM at 0x0 (its debug module lives there), so every test
is rebuilt linked at 0x8000_0000 with tohost at 0x8001_0000 (exported as the
HTIF `tohost` symbol, so Spike stops on the same PASS/FAIL encoding).  The
ISS runs the *same* binary with --mem-base/--tohost and both commit logs are
compared line by line after converting Spike's --log-commits format.

Spike's boot ROM (0x1000) leaves values in a few registers before jumping to
0x8000_0000; those writes are read from Spike's log and preloaded into the
ISS so that both start from identical architectural state.

Excluded: directed/system and nopad/nopad_upper (ECALL/EBREAK/CSR are
deliberately no-ops in this core and the ISS; Spike implements them per the
privileged spec, so ECALL traps to mtvec=0 and never reaches tohost).
"""
import argparse
import concurrent.futures as cf
import os
import re
import subprocess
import sys

SCRIPTS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(SCRIPTS)
sys.path.insert(0, SCRIPTS)
import toolchain                      # noqa: E402
import run_all                        # noqa: E402
from compare_logs import compare      # noqa: E402

BASE, TOHOST = 0x8000_0000, 0x8001_0000
EXCLUDE = {
    "directed/system": "ECALL/EBREAK/CSR are no-ops here, real traps/CSRs in Spike",
    "nopad/nopad_upper": "contains ECALL/EBREAK (no-ops here; trap to mtvec=0 in Spike)",
}
LINE = re.compile(r"core\s+\d+: \d+ 0x([0-9a-f]+) \(0x([0-9a-f]+)\)(.*)")
XREG = re.compile(r"\bx(\d+)\s+0x([0-9a-f]+)")
MEM = re.compile(r"\bmem 0x([0-9a-f]+)(?: 0x([0-9a-f]+))?")


def convert(spike_log, out_path):
    """Spike commit log -> our format. Returns boot-ROM register state."""
    boot, out = {}, []
    with open(spike_log) as fh:
        for ln in fh:
            m = LINE.match(ln.strip())
            if not m:
                continue
            pc, insn, rest = int(m.group(1), 16), int(m.group(2), 16), m.group(3)
            xm = XREG.search(rest)
            if pc < BASE:                       # boot ROM
                if xm:
                    boot[int(xm.group(1))] = int(xm.group(2), 16)
                continue
            rd, wd = 0, 0
            if xm and int(xm.group(1)) != 0:
                rd, wd = int(xm.group(1)), int(xm.group(2), 16)
            line = "PC=%08x INSN=%08x RD=x%02d WD=%08x" % (pc, insn, rd, wd)
            mm = MEM.search(rest)
            done = False
            if mm and mm.group(2) is not None:  # store (loads print the address only)
                addr, data = int(mm.group(1), 16), int(mm.group(2), 16)
                size = {0: 1, 1: 2, 2: 4}[(insn >> 12) & 3]
                off = addr & 3
                lane = ((data & ((1 << 8 * size) - 1)) << 8 * off) & 0xFFFFFFFF
                mask = ((1 << size) - 1) << off
                line += " MEM addr=%08x data=%08x mask=%x" % (addr, lane, mask)
                done = addr == TOHOST
            out.append(line)
            if done:                            # Spike keeps spinning until HTIF polls
                break
    with open(out_path, "w") as fh:
        fh.write("\n".join(out) + "\n")
    return boot


def check(t, outdir):
    d = os.path.join(outdir, t.suite, t.name)
    os.makedirs(d, exist_ok=True)
    base = os.path.join(d, t.name)
    try:
        hexf = toolchain.build(t.sources, base, t.include,
                               t.cflags + ["-DTOHOST=%#x" % TOHOST, "-DTOHOST_ADDR=%#x" % TOHOST,
                                           "-DSTACK_TOP=%#x" % (BASE + 0xFFF0)],
                               linker=os.path.join(ROOT, "tests", "common", "link_spike.ld"))
    except RuntimeError as e:
        return t.id, "BUILD_ERROR", str(e)
    raw = base + ".spike.raw"
    with open(raw, "w") as fh:
        try:
            r = subprocess.run(["spike", "--isa=rv32i", "-m%#x:0x20000" % BASE, "--log-commits",
                                base + ".elf"], stderr=fh, stdout=subprocess.PIPE, timeout=60)
        except subprocess.TimeoutExpired:
            return t.id, "SPIKE_TIMEOUT", ""
    spike_rc = r.returncode
    spike_log = base + ".spike.log"
    boot = convert(raw, spike_log)
    os.remove(raw)
    iss_log = base + ".iss.log"
    cmd = [sys.executable, os.path.join(ROOT, "model", "rv32i_iss.py"), hexf, "--log", iss_log,
           "--mem-base", "%#x" % BASE, "--tohost", "%#x" % TOHOST]
    for k, v in sorted(boot.items()):
        cmd += ["--init-reg", "x%d=%#x" % (k, v)]
    p = subprocess.run(cmd, stdout=subprocess.PIPE, text=True)
    ok, report = compare(spike_log, iss_log, ref_name="SPIKE", dut_name="ISS")
    iss_pass = "ISS RESULT: PASS" in p.stdout
    if not ok:
        return t.id, "MISMATCH", report
    if spike_rc != 0 or not iss_pass:
        return t.id, "FAIL", "spike exit %d, %s" % (spike_rc, p.stdout.strip())
    n = sum(1 for _ in open(iss_log))
    return t.id, "MATCH", "%d instructions" % n


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--filter")
    ap.add_argument("--suite", action="append")
    ap.add_argument("--random", type=int, default=50)
    ap.add_argument("--seed-base", type=int, default=1)
    ap.add_argument("-j", "--jobs", type=int, default=os.cpu_count() or 4)
    args = ap.parse_args()
    if not shutil_which("spike"):
        print("spike not found on PATH: Spike cross-check SKIPPED")
        return 0
    tests, _ = run_all.discover(args)
    skipped = [(t.id, EXCLUDE[t.id]) for t in tests if t.id in EXCLUDE]
    tests = [t for t in tests if t.id not in EXCLUDE]
    outdir = os.path.join(ROOT, "build", "spike")
    with cf.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        results = list(ex.map(lambda t: check(t, outdir), tests))
    lines = ["%-30s %-9s %s" % (tid, st, det.splitlines()[0] if det else "")
             for tid, st, det in results]
    lines += ["%-30s %-9s %s" % (tid, "EXCLUDED", why) for tid, why in skipped]
    nmatch = sum(st == "MATCH" for _, st, _ in results)
    lines.append("SPIKE CROSS-CHECK: %d/%d ISS commit logs identical to Spike" % (nmatch, len(results)))
    print("\n".join(lines))
    for tid, st, det in results:
        if st != "MATCH":
            print("\n==== %s: %s ====\n%s" % (tid, st, det))
    with open(os.path.join(ROOT, "build", "spike_crosscheck.txt"), "w") as fh:
        fh.write("\n".join(lines) + "\n")
    return 0 if nmatch == len(results) else 1


def shutil_which(x):
    import shutil
    return shutil.which(x)


if __name__ == "__main__":
    sys.exit(main())
