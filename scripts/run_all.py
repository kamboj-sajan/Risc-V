#!/usr/bin/env python3
"""run_all.py - one-command regression for the rv32i-pipelined-core.

For every test: build .hex -> run the Python ISS -> run the RTL testbench ->
compare commit logs -> check tohost / assertions, then print a summary table
and the aggregated functional-coverage table.  Exits non-zero on any failure.

  python3 scripts/run_all.py                     # full regression, Icarus, pipelined core
  python3 scripts/run_all.py --sim verilator     # same with Verilator
  python3 scripts/run_all.py --core single       # single-cycle reference core
  python3 scripts/run_all.py --filter hazards/   # regex on "suite/name"
  python3 scripts/run_all.py --filter fwd --waves
"""
import argparse
import concurrent.futures as cf
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

SCRIPTS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(SCRIPTS)
sys.path.insert(0, SCRIPTS)
import toolchain                      # noqa: E402
from compare_logs import compare      # noqa: E402

TESTS = os.path.join(ROOT, "tests")
BUILD = os.path.join(ROOT, "build")
SUITES = ["directed", "hazards", "nopad", "riscv-tests", "programs", "random"]
RVTEST_SKIP = {
    "fence_i": "needs self-modifying code + FENCE.I (Harvard core, Zifencei not implemented)",
    "ma_data": "misaligned loads/stores are not supported",
}
# Hazard-related coverage bins that must be non-zero over a full regression.
HAZARD_BINS = ["fwd_exmem_rs1", "fwd_exmem_rs2", "fwd_memwb_rs1", "fwd_memwb_rs2",
               "fwd_store_data", "fwd_priority", "fwd_load_data", "fwd_into_branch",
               "fwd_into_jalr", "load_use_stall", "branch_taken", "branch_not_taken",
               "jal", "jalr", "flush"]
RTL_TIMEOUT_CYCLES = 1_000_000


class Test:
    def __init__(self, suite, name, sources, include=(), cflags=()):
        self.suite, self.name = suite, name
        self.sources, self.include, self.cflags = list(sources), list(include), list(cflags)
        self.id = "%s/%s" % (suite, name)
        self.res = {"test": self.id, "result": "NOT_RUN"}


# --------------------------------------------------------------- discovery
def discover(args):
    tests, skipped = [], []
    common = os.path.join(TESTS, "common")
    for suite in ("directed", "hazards", "nopad"):
        for f in sorted(glob.glob(os.path.join(TESTS, suite, "*.S"))):
            tests.append(Test(suite, os.path.basename(f)[:-2], [f], [common]))
    rvt = os.path.join(TESTS, "riscv-tests")
    for f in sorted(glob.glob(os.path.join(rvt, "isa", "rv32ui", "*.S"))):
        name = os.path.basename(f)[:-2]
        if name in RVTEST_SKIP:
            skipped.append(("riscv-tests/" + name, RVTEST_SKIP[name]))
            continue
        tests.append(Test("riscv-tests", name, [f],
                          [os.path.join(rvt, "env"), os.path.join(rvt, "isa", "macros", "scalar")]))
    prog = os.path.join(TESTS, "programs")
    for f in sorted(glob.glob(os.path.join(prog, "*.c"))):
        name = os.path.basename(f)[:-2]
        if name == "runtime":
            continue
        tests.append(Test("programs", name,
                          [os.path.join(prog, "crt0.S"), os.path.join(prog, "runtime.c"), f],
                          [prog], ["-O2", "-ffreestanding", "-fno-builtin",
                           "-fno-tree-loop-distribute-patterns", "-Wall", "-Werror"]))
    if args.random:
        gen = os.path.join(TESTS, "random", "gen_random.py")
        outdir = os.path.join(BUILD, "tests", "random_src")
        os.makedirs(outdir, exist_ok=True)
        for seed in range(args.seed_base, args.seed_base + args.random):
            src = os.path.join(outdir, "rand_%04d.S" % seed)
            subprocess.run([sys.executable, gen, "--seed", str(seed), "-o", src], check=True)
            tests.append(Test("random", "rand_%04d" % seed, [src], [common]))
    if args.suite:
        tests = [t for t in tests if t.suite in args.suite]
        skipped = [s for s in skipped if s[0].split("/")[0] in args.suite]
    if args.filter:
        rx = re.compile(args.filter)
        tests = [t for t in tests if rx.search(t.id)]
        skipped = [s for s in skipped if rx.search(s[0])]
    return tests, skipped


# ---------------------------------------------------------- simulator build
def rtl_sources():
    files = sorted(glob.glob(os.path.join(ROOT, "rtl", "*.sv")))
    files += sorted(glob.glob(os.path.join(ROOT, "rtl", "single_cycle", "*.sv")))
    files += [os.path.join(ROOT, "tb", f) for f in ("coverage.sv", "assertions.sv", "tb_top.sv")]
    return files


def lint():
    """verilator --lint-only -Wall on both cores; returns (ok, text)."""
    if not shutil.which("verilator"):
        return True, "lint: verilator not found, SKIPPED"
    rtl = sorted(glob.glob(os.path.join(ROOT, "rtl", "*.sv")))
    rtl += sorted(glob.glob(os.path.join(ROOT, "rtl", "single_cycle", "*.sv")))
    out, ok = [], True
    for top in ("core_top", "core_single_cycle"):
        r = subprocess.run(["verilator", "--lint-only", "-Wall", "-I" + os.path.join(ROOT, "rtl"),
                            "--top-module", top] + rtl,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        warns = [ln for ln in r.stdout.splitlines() if ln.startswith("%")]
        ok &= r.returncode == 0 and not warns
        out.append("lint (verilator -Wall) %-18s %s" % (top, "clean" if not warns else
                                                         "%d warnings" % len(warns)))
        out += warns
    return ok, "\n".join(out)


def build_sim(args, simdir):
    os.makedirs(simdir, exist_ok=True)
    defines = ["SINGLE_CYCLE"] if args.core == "single" else []
    if args.sim == "icarus":
        out = os.path.join(simdir, "sim.vvp")
        cmd = ["iverilog", "-g2012", "-o", out, "-s", "tb_top", "-I", os.path.join(ROOT, "rtl")]
        cmd += ["-D%s" % d for d in defines]
        cmd += ["-Ptb_top.%s" % p for p in args.param]
        cmd += rtl_sources()
        run_cmd = ["vvp", "-n", out]
    else:
        mdir = os.path.join(simdir, "obj")
        cmd = ["verilator", "--binary", "--timing", "-j", "0", "--top-module", "tb_top",
               "-Wno-fatal", "-Wno-lint", "-Wno-style", "-O2", "-Mdir", mdir, "-o", "Vtb_top",
               "-I" + os.path.join(ROOT, "rtl")]
        cmd += ["-D%s" % d for d in defines]
        cmd += ["-G%s" % p for p in args.param]
        cmd += rtl_sources()
        run_cmd = [os.path.join(mdir, "Vtb_top")]
    t0 = time.time()
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode:
        print(r.stdout)
        sys.exit("simulator build failed: %s" % " ".join(cmd))
    print("built %s %s simulator in %.1fs" % (args.sim, args.core, time.time() - t0))
    return run_cmd


# ----------------------------------------------------------------- running
def parse_kv(line):
    return {k: v for k, v in re.findall(r"(\w+)=(\S+)", line)}


def run_test(t, args, run_cmd, rundir):
    res = t.res
    odir = os.path.join(rundir, t.suite, t.name)
    os.makedirs(odir, exist_ok=True)
    hexbase = os.path.join(BUILD, "tests", t.suite, t.name)
    try:
        hexf = toolchain.build(t.sources, hexbase, t.include, t.cflags)
    except RuntimeError as e:
        res.update(result="BUILD_ERROR", detail=str(e))
        return res

    # --- reference model
    iss_log = os.path.join(odir, "iss.log")
    r = subprocess.run([sys.executable, os.path.join(ROOT, "model", "rv32i_iss.py"), hexf,
                        "--log", iss_log], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    m = re.search(r"ISS RESULT: (\w+) tohost=0x([0-9a-f]+) instret=(\d+)", r.stdout)
    if not m:
        res.update(result="ISS_ERROR", detail=r.stdout)
        return res
    res.update(iss_result=m.group(1), iss_tohost=int(m.group(2), 16), iss_instret=int(m.group(3)))
    if args.iss_only:
        res["result"] = "PASS" if m.group(1) == "PASS" else "ISS_" + m.group(1)
        res["instret"] = res["iss_instret"]
        if res["result"] != "PASS":
            res["detail"] = r.stdout
        return res

    # --- RTL
    rtl_log = os.path.join(odir, "rtl.log")
    cov = os.path.join(odir, "coverage.txt")
    cmd = run_cmd + ["+hex=" + hexf, "+commit_log=" + rtl_log, "+cov=" + cov,
                     "+timeout=%d" % RTL_TIMEOUT_CYCLES]
    if args.waves:
        cmd.append("+vcd=" + os.path.join(odir, "waves.vcd"))
    try:
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                           timeout=args.wall_timeout)
    except subprocess.TimeoutExpired:
        res.update(result="SIM_HANG", detail="simulator exceeded %ds wall clock "
                   "(zero-delay loop?)" % args.wall_timeout)
        return res
    with open(os.path.join(odir, "sim.out"), "w") as fh:
        fh.write(r.stdout)
    m = re.search(r"TB RESULT: (\w+)(.*)", r.stdout)
    if not m:
        res.update(result="SIM_ERROR", detail=r.stdout[-3000:])
        return res
    kv = parse_kv(m.group(2))
    status = m.group(1)
    res.update(rtl_result=status, tohost=int(kv.get("tohost", "0"), 16),
               cycles=int(kv.get("cycles", 0)), instret=int(kv.get("instret", 0)),
               stalls=int(kv.get("stalls", 0)), flushes=int(kv.get("flushes", 0)))
    am = re.search(r"ASSERTION FAILURES: (\d+)", r.stdout)
    res["assert_failures"] = int(am.group(1)) if am else -1
    ok, report = compare(iss_log, rtl_log)
    res["log_match"] = ok
    if os.path.exists(cov):
        res["coverage"] = {k: int(v) for k, v in (ln.split() for ln in open(cov) if ln.strip())}

    if res["iss_result"] != "PASS":
        res.update(result="ISS_" + res["iss_result"], detail="ISS tohost=0x%x" % res["iss_tohost"])
    elif status != "PASS":
        res.update(result=status if status in ("TIMEOUT", "FAIL") else "RTL_" + status,
                   detail="tohost=0x%x (test #%d)\n%s" % (res["tohost"], res["tohost"] >> 1,
                                                         "" if ok else report))
    elif not ok:
        res.update(result="MISMATCH", detail=report)
    elif res["assert_failures"] != 0:
        res.update(result="ASSERT_FAIL", detail="\n".join(
            ln for ln in r.stdout.splitlines() if "ASSERT" in ln)[:3000])
    else:
        res["result"] = "PASS"
    return res


# ----------------------------------------------------------------- report
def fmt_table(results, iss_only):
    lines = []
    hdr = "%-30s %-11s %8s %8s %7s %8s %6s" % ("TEST", "RESULT", "CYCLES", "INSTRET",
                                               "STALLS", "FLUSHES", "CPI")
    lines.append(hdr)
    for r in results:
        if iss_only or "cycles" not in r:
            lines.append("%-30s %-11s %8s %8s %7s %8s %6s" % (
                r["test"], r["result"], "-", r.get("instret", "-"), "-", "-", "-"))
        else:
            cpi = r["cycles"] / r["instret"] if r["instret"] else 0.0
            lines.append("%-30s %-11s %8d %8d %7d %8d %6.3f" % (
                r["test"], r["result"], r["cycles"], r["instret"], r["stalls"], r["flushes"], cpi))
    return lines


def coverage_table(results):
    total = {}
    for r in results:
        for k, v in r.get("coverage", {}).items():
            total[k] = total.get(k, 0) + v
    if not total:
        return [], []
    lines = ["", "FUNCTIONAL COVERAGE (summed over %d tests)" % len(results)]
    zero = []
    hz = [k for k in HAZARD_BINS if k in total]
    lines.append("  hazard / control bins:")
    for k in hz:
        flag = "   <-- ZERO (uncovered)" if total[k] == 0 else ""
        if total[k] == 0:
            zero.append(k)
        lines.append("    %-22s %10d%s" % (k, total[k], flag))
    insn = sorted(k for k in total if k.startswith("insn_"))
    lines.append("  retired instructions per opcode:")
    row = []
    for k in insn:
        flag = " !" if total[k] == 0 and k != "insn_other" else "  "
        row.append("%-8s %8d%s" % (k[5:], total[k], flag))
        if len(row) == 4:
            lines.append("    " + "   ".join(row))
            row = []
    if row:
        lines.append("    " + "   ".join(row))
    zero_insn = [k[5:] for k in insn if total[k] == 0 and k != "insn_other"]
    if zero_insn:
        lines.append("  instructions never retired: " + ", ".join(zero_insn))
    other = sorted(k for k in total if k not in hz and not k.startswith("insn_"))
    if other:
        lines.append("  other:")
        for k in other:
            lines.append("    %-22s %10d" % (k, total[k]))
    return lines, zero


def main():
    ap = argparse.ArgumentParser(description="rv32i-pipelined-core regression")
    ap.add_argument("--sim", choices=["icarus", "verilator"], default="icarus")
    ap.add_argument("--core", choices=["pipe", "single"], default="pipe")
    ap.add_argument("--filter", help="regex applied to suite/name")
    ap.add_argument("--suite", action="append", choices=SUITES, help="restrict to suite(s)")
    ap.add_argument("--waves", action="store_true", help="dump a VCD per test")
    ap.add_argument("--iss-only", action="store_true", help="run only the reference model")
    ap.add_argument("--random", type=int, default=50, help="number of random seeds (0 = none)")
    ap.add_argument("--seed-base", type=int, default=1)
    ap.add_argument("--param", action="append", default=[],
                    help="override a tb_top parameter, e.g. FWD_EN=0 (mutation testing)")
    ap.add_argument("--no-lint", action="store_true", help="skip the verilator -Wall lint step")
    ap.add_argument("--wall-timeout", type=int, default=900, help="seconds per simulation")
    ap.add_argument("-j", "--jobs", type=int, default=os.cpu_count() or 4)
    ap.add_argument("-v", "--verbose", action="store_true", help="print failure details")
    args = ap.parse_args()

    tests, skipped = discover(args)
    if not tests:
        sys.exit("no tests selected")
    tag = "%s-%s%s" % (args.core, args.sim, "".join("-" + p for p in args.param))
    rundir = os.path.join(BUILD, "run", "iss" if args.iss_only else tag)
    print("toolchain: %sgcc   tests: %d   jobs: %d" % (toolchain.prefix(), len(tests), args.jobs))
    lint_ok, lint_text = (True, "") if args.iss_only or args.no_lint else lint()
    if lint_text:
        print(lint_text)
    run_cmd = None if args.iss_only else build_sim(args, os.path.join(BUILD, "sim", tag))

    t0 = time.time()
    with cf.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        list(ex.map(lambda t: run_test(t, args, run_cmd, rundir), tests))
    results = [t.res for t in tests]
    elapsed = time.time() - t0

    lines = fmt_table(results, args.iss_only)
    npass = sum(r["result"] == "PASS" for r in results)
    for s, why in skipped:
        lines.append("%-30s %-11s (%s)" % (s, "SKIPPED", why))
    by_suite = {}
    for r in results:
        s = r["test"].split("/")[0]
        p, n = by_suite.get(s, (0, 0))
        by_suite[s] = (p + (r["result"] == "PASS"), n + 1)
    lines.append("")
    lines.append("per suite: " + "  ".join("%s %d/%d" % (s, p, n) for s, (p, n) in by_suite.items()))
    if not args.iss_only:
        afail = sum(max(r.get("assert_failures", 0), 0) for r in results)
        lines.append("assertion failures (all tests): %d" % afail)
    cov_lines, zero_bins = ([], []) if args.iss_only else coverage_table(results)
    lines += cov_lines
    if lint_text:
        lines.append(lint_text)
    lines.append("")
    lines.append("SUMMARY: %d/%d passed  (%s, %s core, %.1fs)" % (
        npass, len(results), "ISS only" if args.iss_only else args.sim, args.core, elapsed))
    print("\n".join(lines))

    failed = [r for r in results if r["result"] != "PASS"]
    for r in failed[: (None if args.verbose else 5)]:
        print("\n==== %s: %s ====\n%s" % (r["test"], r["result"], r.get("detail", "")))

    os.makedirs(BUILD, exist_ok=True)
    with open(os.path.join(BUILD, "results_%s.json" % ("iss" if args.iss_only else tag)), "w") as fh:
        json.dump({"args": vars(args), "results": results, "skipped": skipped}, fh, indent=1)
    with open(os.path.join(BUILD, "regression_%s.txt" % ("iss" if args.iss_only else tag)), "w") as fh:
        fh.write("\n".join(lines) + "\n")

    full_run = not args.filter and not args.suite
    cov_fail = bool(zero_bins) and full_run and args.core == "pipe" and not args.param
    if cov_fail:
        print("coverage hole: hazard bins with zero hits: %s" % ", ".join(zero_bins))
    if not lint_ok:
        print("lint FAILED")
    return 1 if failed or cov_fail or not lint_ok else 0


if __name__ == "__main__":
    sys.exit(main())
