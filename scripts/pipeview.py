#!/usr/bin/env python3
"""pipeview.py - VCD-derived pipeline diagrams and SVG waveforms.

Reads a VCD dumped by the testbench (run_all.py --waves) and, for the first
occurrence of an event (forwarding, load-use stall, taken-branch flush),
prints a per-cycle table of which instruction is in which stage and renders
an SVG timing diagram of the key control signals.

Cycle numbers are the value of the core's `cycles` performance counter
during that clock period (cycle 0 is the first cycle after reset, in which
PC 0x0 is fetched).  Signals are sampled on the falling edge, i.e. the
settled values of each cycle.

  python3 scripts/pipeview.py build/run/pipe-icarus/hazards/fwd_ex_ex/waves.vcd \
      --dis build/tests/hazards/fwd_ex_ex.dis --event fwd --svg out.svg
"""
import argparse
import re
import sys

SIGS = {
    "clk": "tb_top.clk", "rst": "tb_top.rst", "cycles": "tb_top.dut.perf_cycles",
    "pc": "tb_top.dut.pc", "ifid_pc": "tb_top.dut.ifid_pc", "ifid_valid": "tb_top.dut.ifid_valid",
    "idex_pc": "tb_top.dut.idex_pc", "idex_valid": "tb_top.dut.idex_valid",
    "exmem_pc": "tb_top.dut.exmem_pc", "exmem_valid": "tb_top.dut.exmem_valid",
    "memwb_pc": "tb_top.dut.memwb_pc", "memwb_valid": "tb_top.dut.memwb_valid",
    "fwd_a": "tb_top.dut.fwd_a", "fwd_b": "tb_top.dut.fwd_b",
    "pc_stall": "tb_top.dut.pc_stall", "idex_flush": "tb_top.dut.idex_flush",
    "ifid_flush": "tb_top.dut.ifid_flush", "redirect": "tb_top.dut.ex_redirect",
    "target": "tb_top.dut.ex_target", "ex_rs1_val": "tb_top.dut.ex_rs1_val",
    "ex_rs2_val": "tb_top.dut.ex_rs2_val", "commit_valid": "tb_top.commit_valid",
    "commit_pc": "tb_top.commit_pc",
}


def parse_vcd(path):
    """Return list of per-cycle snapshots (sampled at each falling clk edge)."""
    want = {v: k for k, v in SIGS.items()}
    ids, scope, vals = {}, [], {}
    snaps = []
    with open(path) as fh:
        it = iter(fh)
        for line in it:
            t = line.split()
            if not t:
                continue
            if t[0] == "$scope":
                scope.append(t[2])
            elif t[0] == "$upscope":
                scope.pop()
            elif t[0] == "$var":
                name = ".".join(scope + [t[4]])
                if name in want:
                    ids.setdefault(t[3], []).append(want[name])
            elif t[0] == "$enddefinitions":
                break
        clk_id = next(i for i, n in ids.items() if "clk" in n)
        prev_clk = None
        for line in it:
            line = line.strip()
            if not line or line[0] in "$":
                continue
            if line[0] == "#":
                continue
            if line[0] in "01xz":
                val, ident = line[0], line[1:]
            elif line[0] == "b":
                val, ident = line[1:].split()
            else:
                continue
            if ident not in ids:
                continue
            for n in ids[ident]:
                vals[n] = val
            if ident == clk_id:
                if prev_clk == "1" and val == "0":
                    snaps.append(dict(vals))
                prev_clk = val
    return snaps


def num(s, default=0):
    try:
        return int(s, 2)
    except (TypeError, ValueError):
        return default


def load_dis(path):
    dis = {}
    if not path:
        return dis
    for ln in open(path):
        m = re.match(r"\s+([0-9a-f]+):\s+[0-9a-f]{8}\s+(.*)", ln)
        if m:
            dis[int(m.group(1), 16)] = re.sub(r"\s+", " ", m.group(2).split("#")[0].split("<")[0]).strip()
    return dis


def find_event(snaps, event, skip=0):
    hits = []
    for i, s in enumerate(snaps):
        if num(s.get("rst"), 1):
            continue
        if event == "fwd" and num(s.get("idex_valid")) and (num(s.get("fwd_a")) == 2 or num(s.get("fwd_b")) == 2) \
                and (num(s.get("fwd_a")) == 1 or num(s.get("fwd_b")) == 1):
            hits.append(i)    # EX/MEM on one operand and MEM/WB on the other
        elif event == "stall" and num(s.get("pc_stall")):
            hits.append(i)
        elif event == "flush" and num(s.get("redirect")):
            hits.append(i)
    return hits[skip] if len(hits) > skip else None


def stage(s, pc, valid, dis):
    if not num(s.get(valid)):
        return "(bubble)"
    p = num(s.get(pc))
    return "%04x %s" % (p, dis.get(p, ""))


def table(snaps, center, before, after, dis):
    rows = []
    hdr = "%-5s | %-24s | %-24s | %-24s | %-24s | %-24s | %s" % (
        "cycle", "IF", "ID", "EX", "MEM", "WB", "events")
    rows.append(hdr)
    rows.append("-" * len(hdr))
    for s in snaps[max(0, center - before): center + after + 1]:
        ev = []
        fa, fb = num(s.get("fwd_a")), num(s.get("fwd_b"))
        names = {1: "MEM/WB", 2: "EX/MEM"}
        if num(s.get("idex_valid")):
            if fa:
                ev.append("rs1<-%s(%08x)" % (names[fa], num(s.get("ex_rs1_val"))))
            if fb:
                ev.append("rs2<-%s(%08x)" % (names[fb], num(s.get("ex_rs2_val"))))
        if num(s.get("pc_stall")):
            ev.append("LOAD-USE STALL (hold PC, IF/ID; bubble->ID/EX)")
        if num(s.get("redirect")):
            ev.append("REDIRECT->%04x, flush IF/ID+ID/EX" % num(s.get("target")))
        if num(s.get("commit_valid")):
            ev.append("commit %04x" % num(s.get("commit_pc")))
        rows.append("%5d | %-24.24s | %-24.24s | %-24.24s | %-24.24s | %-24.24s | %s" % (
            num(s.get("cycles")), "%04x %s" % (num(s.get("pc")), dis.get(num(s.get("pc")), "")),
            stage(s, "ifid_pc", "ifid_valid", dis), stage(s, "idex_pc", "idex_valid", dis),
            stage(s, "exmem_pc", "exmem_valid", dis), stage(s, "memwb_pc", "memwb_valid", dis),
            "; ".join(ev)))
    return "\n".join(rows)


def svg(snaps, center, before, after, title, path):
    win = snaps[max(0, center - before): center + after + 1]
    traces = [("cycle", "cycles", "num"), ("PC (IF)", "pc", "hex"), ("ID pc", "ifid_pc", "hex"),
              ("ID valid", "ifid_valid", "bit"), ("EX pc", "idex_pc", "hex"),
              ("EX valid", "idex_valid", "bit"), ("MEM pc", "exmem_pc", "hex"),
              ("WB pc", "memwb_pc", "hex"), ("fwd_a", "fwd_a", "num"), ("fwd_b", "fwd_b", "num"),
              ("pc_stall", "pc_stall", "bit"), ("ex_redirect", "redirect", "bit"),
              ("idex_flush", "idex_flush", "bit"), ("commit_valid", "commit_valid", "bit")]
    cw, rh, lw = 64, 26, 110
    W, H = lw + cw * len(win) + 10, 40 + rh * (len(traces) + 1)
    o = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" font-family="monospace" '
         'font-size="11">' % (W, H),
         '<rect width="100%" height="100%" fill="#ffffff"/>',
         '<text x="8" y="18" font-size="13" font-weight="bold" fill="#111">%s</text>' % title]
    y0 = 34
    # clock row
    o.append('<text x="8" y="%d" fill="#333">clk</text>' % (y0 + 16))
    for i in range(len(win)):
        x = lw + i * cw
        o.append('<polyline fill="none" stroke="#555" points="%d,%d %d,%d %d,%d %d,%d %d,%d"/>' % (
            x, y0 + 20, x, y0 + 4, x + cw // 2, y0 + 4, x + cw // 2, y0 + 20, x + cw, y0 + 20))
    for r, (label, key, kind) in enumerate(traces, start=1):
        y = y0 + r * rh
        o.append('<text x="8" y="%d" fill="#333">%s</text>' % (y + 16, label))
        for i, s in enumerate(win):
            x = lw + i * cw
            v = num(s.get(key))
            hl = key in ("pc_stall", "redirect", "idex_flush") and v
            hl |= key in ("fwd_a", "fwd_b") and v
            if kind == "bit":
                yy = y + 4 if v else y + 20
                o.append('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="%s" stroke-width="2"/>' % (
                    x, yy, x + cw, yy, "#c0392b" if hl else "#1f6feb"))
                if i and num(win[i - 1].get(key)) != v:
                    o.append('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#1f6feb" stroke-width="2"/>'
                             % (x, y + 4, x, y + 20))
            else:
                txt = ("%04x" % v) if kind == "hex" else str(v)
                if key.endswith("_pc") and key != "pc":
                    vkey = {"ifid_pc": "ifid_valid", "idex_pc": "idex_valid",
                            "exmem_pc": "exmem_valid", "memwb_pc": "memwb_valid"}[key]
                    if not num(s.get(vkey)):
                        txt = "bub"
                fill = "#fde2e1" if hl or txt == "bub" else "#eef4ff"
                o.append('<polygon points="%d,%d %d,%d %d,%d %d,%d %d,%d %d,%d" fill="%s" stroke="#1f6feb"/>' % (
                    x + 3, y + 12, x + 7, y + 4, x + cw - 3, y + 4, x + cw + 1, y + 12,
                    x + cw - 3, y + 20, x + 7, y + 20, fill))
                o.append('<text x="%d" y="%d" text-anchor="middle" fill="#111">%s</text>' % (
                    x + cw // 2 + 2, y + 16, txt))
    o.append("</svg>")
    with open(path, "w") as fh:
        fh.write("\n".join(o))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("vcd")
    ap.add_argument("--dis", help="objdump disassembly for annotation")
    ap.add_argument("--event", choices=["fwd", "stall", "flush"], required=True)
    ap.add_argument("--skip", type=int, default=0, help="use the N-th occurrence")
    ap.add_argument("--before", type=int, default=4)
    ap.add_argument("--after", type=int, default=5)
    ap.add_argument("--svg")
    ap.add_argument("--title", default="")
    a = ap.parse_args()
    snaps = parse_vcd(a.vcd)
    c = find_event(snaps, a.event, a.skip)
    if c is None:
        sys.exit("event not found")
    print(table(snaps, c, a.before, a.after, load_dis(a.dis)))
    if a.svg:
        svg(snaps, c, a.before, a.after, a.title or a.event, a.svg)


if __name__ == "__main__":
    main()
