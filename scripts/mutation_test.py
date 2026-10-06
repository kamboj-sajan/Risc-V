#!/usr/bin/env python3
"""mutation_test.py - prove the tests are sensitive to each hazard mechanism.

Re-runs the directed + hazard suites with forwarding, the load-use stall or
the branch flush disabled (tb_top parameters FWD_EN / STALL_EN / FLUSH_EN).
Every mutant must be killed, i.e. make at least one test fail.  Exit status
is non-zero if any mutant survives.
"""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUTANTS = ["FWD_EN=0", "STALL_EN=0", "FLUSH_EN=0"]


def main():
    survived = 0
    lines = []
    for m in MUTANTS:
        subprocess.run([sys.executable, os.path.join(ROOT, "scripts", "run_all.py"), "--suite", "directed",
                        "--suite", "hazards", "--random", "0", "--no-lint", "--param", m],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        res = json.load(open(os.path.join(ROOT, "build", "results_pipe-icarus-%s.json" % m)))["results"]
        for suite in ("directed", "hazards"):
            rs = [r for r in res if r["test"].startswith(suite + "/")]
            bad = [r for r in rs if r["result"] != "PASS"]
            kinds = sorted({r["result"] for r in bad})
            lines.append("%-11s %-9s killed by %2d/%2d tests (%s)" % (m, suite, len(bad), len(rs),
                                                                    ", ".join(kinds) or "-"))
        if all(r["result"] == "PASS" for r in res):
            survived += 1
            lines.append("%-11s SURVIVED" % m)
        hz = sorted(r["test"].split("/")[1] for r in res if r["test"].startswith("hazards/")
                    and r["result"] != "PASS")
        lines.append("%-11s failing hazard tests: %s" % (m, " ".join(hz)))
    lines.append("MUTATION SUMMARY: %d/%d mutants killed" % (len(MUTANTS) - survived, len(MUTANTS)))
    print("\n".join(lines))
    return 1 if survived else 0


if __name__ == "__main__":
    sys.exit(main())
