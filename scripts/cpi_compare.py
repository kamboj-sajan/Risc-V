#!/usr/bin/env python3
"""cpi_compare.py - single-cycle vs pipelined CPI from two run_all.py result
files (build/results_single-<sim>.json and build/results_pipe-<sim>.json)."""
import argparse
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(path):
    return {r["test"]: r for r in json.load(open(path))["results"] if r.get("result") == "PASS"}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--sim", default="icarus")
    ap.add_argument("--filter", default="programs/")
    a = ap.parse_args()
    single = load(os.path.join(ROOT, "build", "results_single-%s.json" % a.sim))
    pipe = load(os.path.join(ROOT, "build", "results_pipe-%s.json" % a.sim))
    rows = sorted(t for t in single if t in pipe and a.filter in t)
    print("%-24s %8s %9s %9s %7s %7s %8s %8s" % ("PROGRAM", "INSTRET", "SC_CYC", "PIPE_CYC",
                                                 "SC_CPI", "P_CPI", "STALLS", "FLUSHES"))
    for t in rows:
        s, p = single[t], pipe[t]
        assert s["instret"] == p["instret"], t
        print("%-24s %8d %9d %9d %7.3f %7.3f %8d %8d" % (
            t, p["instret"], s["cycles"], p["cycles"], s["cycles"] / s["instret"],
            p["cycles"] / p["instret"], p["stalls"], p["flushes"]))


if __name__ == "__main__":
    main()
