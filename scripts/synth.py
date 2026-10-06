#!/usr/bin/env python3
"""synth.py - Yosys synthesis (+ optional nextpnr timing) of the cores.

1. Area of the core logic only: imem/dmem are turned into blackboxes, so the
   numbers exclude the 2 x 64 KiB memories.  Reported for generic gates,
   iCE40 (synth_ice40) and ECP5 (synth_ecp5).
2. fmax: syn/syn_top.sv wraps each core with 256-word (1 KiB) imem/dmem
   (async-read -> LUT ROM / distributed RAM; imem initialised from a test
   image) and is placed & routed with nextpnr-ecp5 on an LFE5U-85F.
Only runs what is installed; writes build/syn/report.txt.
"""
import glob
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "build", "syn")
RTL = sorted(glob.glob(os.path.join(ROOT, "rtl", "*.sv"))) + \
    sorted(glob.glob(os.path.join(ROOT, "rtl", "single_cycle", "*.sv")))


def yosys(script, log):
    r = subprocess.run(["yosys", "-q", "-l", log, "-p", script], stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, text=True)
    if r.returncode:
        print(r.stdout[-4000:])
        raise SystemExit("yosys failed, see %s" % log)
    return open(log).read()


def read_cmd(init_hex=None):
    files = list(RTL)
    if init_hex:   # `define MEM_INIT_FILE via a header (avoids quoting a string define)
        hdr = os.path.join(OUT, "mem_init_defs.svh")
        with open(hdr, "w") as fh:
            fh.write('`define MEM_INIT_FILE "%s"\n' % init_hex)
        files.insert(0, hdr)
    return "read_verilog -sv -DSYNTHESIS -I%s %s;" % (os.path.join(ROOT, "rtl"), " ".join(files))


def area(top, target, reuse=False):
    log = os.path.join(OUT, "area_%s_%s.log" % (top, target))
    if reuse and os.path.exists(log) and "design hierarchy" in open(log).read():
        return open(log).read().split("Printing statistics.")[-1]
    synth = {"generic": "synth -top %s; abc -g AND,NAND,OR,NOR,XOR,XNOR,MUX; opt_clean" % top,
             "ice40": "synth_ice40 -top %s" % top,
             "ecp5": "synth_ecp5 -top %s" % top}[target]
    text = yosys(read_cmd() + " blackbox imem dmem; hierarchy -top %s; %s; stat" % (top, synth), log)
    return text.split("Printing statistics.")[-1]


def summarize(stat, target):
    """Totals from the final 'design hierarchy' block (counts incl. submodules)."""
    blk = stat.split("=== design hierarchy ===")[-1]
    counts = {}
    for c, name in re.findall(r"^\s+(\d+)\s+(\S+)\s*$", blk, re.M):
        counts[name] = counts.get(name, 0) + int(c)

    def n(pat):
        return sum(v for k, v in counts.items() if re.fullmatch(pat, k))
    if target == "ice40":
        luts, ffs, carry = n(r"SB_LUT4"), n(r"SB_DFF\w*"), n(r"SB_CARRY")
        return "SB_LUT4=%d  SB_DFF*=%d  SB_CARRY=%d" % (luts, ffs, carry)
    if target == "ecp5":
        luts, ffs, ccu = n(r"LUT4"), n(r"TRELLIS_FF"), n(r"CCU2C")
        ram = n(r"TRELLIS_DPR16X4")
        return "LUT4=%d  TRELLIS_FF=%d  CCU2C=%d  DPR16X4(LUTRAM)=%d  L6MUX21/PFUMX=%d" % (
            luts, ffs, ccu, ram, n(r"L6MUX21") + n(r"PFUMX"))
    gates = n(r"\$_(AND|NAND|OR|NOR|XOR|XNOR|NOT|ANDNOT|ORNOT)_")
    muxes = n(r"\$_MUX_")
    ffs = n(r"\$_\w*DFF\w*_")
    return "logic gates=%d  MUX2=%d  flip-flops=%d" % (gates, muxes, ffs)


def fmax(single, init_hex):
    tag = "single" if single else "pipe"
    js = os.path.join(OUT, "syn_%s.json" % tag)
    yosys(read_cmd(init_hex) +
          " read_verilog -sv %s; hierarchy -top syn_top -chparam SINGLE %d;"
          " synth_ecp5 -top syn_top -json %s; stat" % (os.path.join(ROOT, "syn", "syn_top.sv"),
                                                      int(single), js),
          os.path.join(OUT, "fmax_%s_yosys.log" % tag))
    log = os.path.join(OUT, "fmax_%s_nextpnr.log" % tag)
    r = subprocess.run(["nextpnr-ecp5", "--85k", "--package", "CABGA381", "--json", js,
                        "--freq", "25", "--seed", "1", "--timing-allow-fail", "--log", log],
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    text = open(log).read() if os.path.exists(log) else r.stdout
    f = re.findall(r"Max frequency for clock\s+'[^']*':\s+([\d.]+) MHz", text)
    util = re.findall(r"^Info:\s+(TRELLIS_COMB|TRELLIS_FF|TRELLIS_RAMW):\s+(\d+)/\s*(\d+)", text, re.M)
    return (float(f[-1]) if f else None), util, r.returncode


def main():
    if not shutil.which("yosys"):
        print("yosys not found: synthesis SKIPPED")
        return 0
    os.makedirs(OUT, exist_ok=True)
    rep = ["Yosys %s" % subprocess.run(["yosys", "-V"], stdout=subprocess.PIPE, text=True).stdout.strip(),
           "", "Core logic only (imem/dmem blackboxed):"]
    for top in ("core_top", "core_single_cycle"):
        for target in ("generic", "ice40", "ecp5"):
            rep.append("  %-18s %-8s %s" % (top, target,
                                             summarize(area(top, target, "--reuse" in sys.argv), target)))
            print(rep[-1], flush=True)
    if shutil.which("nextpnr-ecp5"):
        # imem image: first 256 words of a real test (hazards/branches, has ALU/branch/jump/load/store)
        src = os.path.join(ROOT, "build", "tests", "hazards", "branches.hex")
        if not os.path.exists(src):
            raise SystemExit("build the tests first (python3 scripts/run_all.py)")
        init = os.path.join(OUT, "imem_init.hex")
        with open(src) as fi, open(init, "w") as fo:
            fo.writelines(fi.readlines()[:256])
        rep += ["", "ECP5 LFE5U-85F CABGA381, nextpnr-ecp5 --seed 1, 256-word imem/dmem, syn/syn_top.sv:"]
        for single in (False, True):
            f, util, rc = fmax(single, init)
            name = "core_single_cycle" if single else "core_top (pipelined)"
            rep.append("  %-22s fmax = %s MHz   %s%s" % (
                name, "%.2f" % f if f else "n/a",
                "  ".join("%s %s/%s" % u for u in util), "" if rc == 0 else "  (nextpnr rc=%d)" % rc))
            print(rep[-1], flush=True)
    else:
        rep.append("nextpnr-ecp5 not found: fmax SKIPPED")
    with open(os.path.join(OUT, "report.txt"), "w") as fh:
        fh.write("\n".join(rep) + "\n")
    print("\n".join(rep))
    return 0


if __name__ == "__main__":
    sys.exit(main())
