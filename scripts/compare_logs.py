#!/usr/bin/env python3
"""compare_logs.py - diff an ISS commit log against an RTL commit log.

Reports the first mismatching retired instruction with ~5 lines of context
from both logs.  Exit status 0 when the logs are identical.
"""
import argparse
import sys

CONTEXT = 5


def _read(path):
    with open(path) as fh:
        return [ln.rstrip("\n") for ln in fh if ln.strip()]


def compare(ref_path, dut_path, context=CONTEXT, ref_name="ISS", dut_name="RTL"):
    """Returns (ok, report_text)."""
    ref, dut = _read(ref_path), _read(dut_path)
    n = min(len(ref), len(dut))
    first = next((i for i in range(n) if ref[i] != dut[i]), None)
    if first is None and len(ref) == len(dut):
        return True, "logs match (%d instructions)" % len(ref)

    out = []
    if first is None:
        first = n
        out.append("length mismatch: %s retired %d instructions, %s retired %d"
                   % (ref_name, len(ref), dut_name, len(dut)))
    else:
        out.append("first mismatch at retired instruction #%d (line %d)" % (first, first + 1))
    lo = max(0, first - context)
    for name, log in ((ref_name, ref), (dut_name, dut)):
        out.append("--- %s (%s) ---" % (name, ref_path if log is ref else dut_path))
        for i in range(lo, min(len(log), first + context + 1)):
            mark = ">>" if i == first else "  "
            out.append("%s %6d: %s" % (mark, i, log[i]))
        if first >= len(log):
            out.append(">> %6d: <end of log>" % first)
    if first < n:
        r, d = ref[first].split(), dut[first].split()
        diffs = [f"{a} != {b}" for a, b in zip(r, d) if a != b]
        if len(r) != len(d):
            diffs.append("field count %d != %d" % (len(r), len(d)))
        out.append("differing fields (%s vs %s): %s" % (ref_name, dut_name, ", ".join(diffs)))
    return False, "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ref", help="reference (ISS) commit log")
    ap.add_argument("dut", help="DUT (RTL) commit log")
    ap.add_argument("-c", "--context", type=int, default=CONTEXT)
    a = ap.parse_args()
    ok, text = compare(a.ref, a.dut, a.context)
    print(text)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
