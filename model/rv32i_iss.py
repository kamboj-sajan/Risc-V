#!/usr/bin/env python3
"""rv32i_iss.py - golden reference instruction-set simulator for RV32I.

Implements the same platform as the RTL:
  * one 64 KiB memory image at 0x0000_0000-0x0000_FFFF, loaded from a
    word-per-line $readmemh-style .hex file (shared by instruction fetch and
    data accesses; the RTL keeps two copies, which is equivalent because
    tests never modify code)
  * tohost MMIO at 0x0001_0000: a store there ends the run
      value 1      -> PASS
      other value  -> FAIL (riscv-tests convention: code = (testnum<<1)|1)
  * loads outside RAM return 0, stores outside RAM (other than tohost) are
    dropped
  * FENCE / ECALL / EBREAK / CSR* retire as no-ops (no register write)
  * misaligned loads/stores are not supported: the ISS stops with MISALIGNED

Every retired instruction is written to the commit log as
  PC=%08x INSN=%08x RD=x%02d WD=%08x[ MEM addr=%08x data=%08x mask=%x]
RD/WD are x00/00000000 when no architectural register is written (including
writes to x0).  The MEM suffix appears only on stores; data is the store data
placed on its byte lanes (disabled lanes zero) and mask is the byte enable.
"""

import argparse
import sys

MEM_SIZE = 0x10000
TOHOST = 0x0001_0000
MASK32 = 0xFFFF_FFFF
DEFAULT_MAX_INSNS = 1_000_000


def sext(value, bits):
    sign = 1 << (bits - 1)
    return ((value & ((1 << bits) - 1)) ^ sign) - sign


def to_s32(v):
    return v - (1 << 32) if v & 0x8000_0000 else v


def load_hex(path, size=MEM_SIZE):
    """Load a $readmemh word-per-line file (supports @word_address lines)."""
    mem = bytearray(size)
    waddr = 0
    with open(path) as fh:
        for raw in fh:
            line = raw.split("//")[0].strip()
            if not line:
                continue
            for tok in line.split():
                if tok.startswith("@"):
                    waddr = int(tok[1:], 16)
                    continue
                word = int(tok, 16)
                byte = waddr * 4
                if byte + 4 <= size:
                    mem[byte:byte + 4] = word.to_bytes(4, "little")
                waddr += 1
    return mem


class StopSim(Exception):
    def __init__(self, status, code=0):
        super().__init__(status)
        self.status = status
        self.code = code


class RV32I:
    def __init__(self, mem, log=None, base=0, tohost=TOHOST):
        self.mem = mem
        self.base = base          # address of mem[0] (0 for the core; 0x8000_0000 for Spike runs)
        self.tohost_addr = tohost
        self.x = [0] * 32
        self.pc = 0
        self.log = log
        self.instret = 0
        self.tohost = None
        self.warnings = 0

    # ---------------------------------------------------------------- memory
    def _check_align(self, addr, size):
        if addr % size:
            raise StopSim("MISALIGNED", addr)

    def load(self, addr, size, signed):
        self._check_align(addr, size)
        off = addr - self.base
        if off < 0 or off + size > MEM_SIZE:
            return 0  # outside RAM: reads as zero
        v = int.from_bytes(self.mem[off:off + size], "little")
        return sext(v, size * 8) & MASK32 if signed else v

    def store(self, addr, size, value):
        """Returns (lane_data, mask) as seen on the 32-bit data bus."""
        self._check_align(addr, size)
        off = addr & 3
        value &= (1 << (size * 8)) - 1
        lane = (value << (8 * off)) & MASK32
        mask = ((1 << size) - 1) << off
        ram = addr - self.base
        if addr == self.tohost_addr:
            self.tohost = value
        elif 0 <= ram and ram + size <= MEM_SIZE:
            self.mem[ram:ram + size] = value.to_bytes(size, "little")
        return lane, mask

    def fetch(self, pc):
        if pc % 4:
            raise StopSim("MISALIGNED_FETCH", pc)
        off = pc - self.base
        if off < 0 or off + 4 > MEM_SIZE:
            raise StopSim("FETCH_FAULT", pc)
        return int.from_bytes(self.mem[off:off + 4], "little")

    # ------------------------------------------------------------------ step
    def step(self):
        pc = self.pc
        insn = self.fetch(pc)
        x = self.x
        opcode = insn & 0x7F
        rd = (insn >> 7) & 0x1F
        f3 = (insn >> 12) & 0x7
        rs1 = (insn >> 15) & 0x1F
        rs2 = (insn >> 20) & 0x1F
        f7 = insn >> 25
        a = x[rs1]
        b = x[rs2]
        next_pc = (pc + 4) & MASK32
        wd = None          # value written to rd (None -> no write)
        mem = None         # (addr, lane_data, mask) for stores

        if opcode == 0x37:                                   # LUI
            wd = insn & 0xFFFF_F000
        elif opcode == 0x17:                                 # AUIPC
            wd = (pc + (insn & 0xFFFF_F000)) & MASK32
        elif opcode == 0x6F:                                 # JAL
            imm = sext(((insn >> 31) & 1) << 20 | ((insn >> 12) & 0xFF) << 12 |
                       ((insn >> 20) & 1) << 11 | ((insn >> 21) & 0x3FF) << 1, 21)
            wd = next_pc
            next_pc = (pc + imm) & MASK32
        elif opcode == 0x67 and f3 == 0:                     # JALR
            imm = sext(insn >> 20, 12)
            wd = next_pc
            next_pc = (a + imm) & MASK32 & ~1
        elif opcode == 0x63:                                 # branches
            imm = sext(((insn >> 31) & 1) << 12 | ((insn >> 7) & 1) << 11 |
                       ((insn >> 25) & 0x3F) << 5 | ((insn >> 8) & 0xF) << 1, 13)
            if f3 == 0:
                taken = a == b                               # BEQ
            elif f3 == 1:
                taken = a != b                               # BNE
            elif f3 == 4:
                taken = to_s32(a) < to_s32(b)                # BLT
            elif f3 == 5:
                taken = to_s32(a) >= to_s32(b)               # BGE
            elif f3 == 6:
                taken = a < b                                # BLTU
            elif f3 == 7:
                taken = a >= b                               # BGEU
            else:
                taken = self._illegal(insn)
            if taken:
                next_pc = (pc + imm) & MASK32
        elif opcode == 0x03:                                 # loads
            addr = (a + sext(insn >> 20, 12)) & MASK32
            if f3 == 0:
                wd = self.load(addr, 1, True)                # LB
            elif f3 == 1:
                wd = self.load(addr, 2, True)                # LH
            elif f3 == 2:
                wd = self.load(addr, 4, False)               # LW
            elif f3 == 4:
                wd = self.load(addr, 1, False)               # LBU
            elif f3 == 5:
                wd = self.load(addr, 2, False)               # LHU
            else:
                self._illegal(insn)
        elif opcode == 0x23:                                 # stores
            imm = sext((f7 << 5) | rd, 12)
            addr = (a + imm) & MASK32
            size = {0: 1, 1: 2, 2: 4}.get(f3)
            if size is None:
                self._illegal(insn)
            else:
                lane, mask = self.store(addr, size, b)
                mem = (addr, lane, mask)
        elif opcode == 0x13:                                 # OP-IMM
            imm = sext(insn >> 20, 12) & MASK32
            shamt = rs2
            if f3 == 0:
                wd = (a + imm) & MASK32                      # ADDI
            elif f3 == 2:
                wd = int(to_s32(a) < to_s32(imm))            # SLTI
            elif f3 == 3:
                wd = int(a < imm)                            # SLTIU
            elif f3 == 4:
                wd = a ^ imm                                 # XORI
            elif f3 == 6:
                wd = a | imm                                 # ORI
            elif f3 == 7:
                wd = a & imm                                 # ANDI
            elif f3 == 1 and f7 == 0:
                wd = (a << shamt) & MASK32                   # SLLI
            elif f3 == 5 and f7 == 0:
                wd = a >> shamt                              # SRLI
            elif f3 == 5 and f7 == 0x20:
                wd = (to_s32(a) >> shamt) & MASK32           # SRAI
            else:
                self._illegal(insn)
        elif opcode == 0x33:                                 # OP
            shamt = b & 0x1F
            key = (f7, f3)
            if key == (0, 0):
                wd = (a + b) & MASK32                        # ADD
            elif key == (0x20, 0):
                wd = (a - b) & MASK32                        # SUB
            elif key == (0, 1):
                wd = (a << shamt) & MASK32                   # SLL
            elif key == (0, 2):
                wd = int(to_s32(a) < to_s32(b))              # SLT
            elif key == (0, 3):
                wd = int(a < b)                              # SLTU
            elif key == (0, 4):
                wd = a ^ b                                   # XOR
            elif key == (0, 5):
                wd = a >> shamt                              # SRL
            elif key == (0x20, 5):
                wd = (to_s32(a) >> shamt) & MASK32           # SRA
            elif key == (0, 6):
                wd = a | b                                   # OR
            elif key == (0, 7):
                wd = a & b                                   # AND
            else:
                self._illegal(insn)
        elif opcode in (0x0F, 0x73):                         # FENCE, SYSTEM
            pass                                             # retire as no-op
        else:
            self._illegal(insn)

        if wd is not None and rd != 0:
            x[rd] = wd
            log_rd, log_wd = rd, wd
        else:
            log_rd, log_wd = 0, 0

        if self.log is not None:
            line = "PC=%08x INSN=%08x RD=x%02d WD=%08x" % (pc, insn, log_rd, log_wd)
            if mem is not None:
                line += " MEM addr=%08x data=%08x mask=%x" % mem
            self.log.write(line + "\n")

        self.pc = next_pc
        self.instret += 1
        if self.tohost is not None:
            raise StopSim("PASS" if self.tohost == 1 else "FAIL", self.tohost)

    def _illegal(self, insn):
        # Unknown encodings retire as no-ops, matching the RTL decoder.
        self.warnings += 1
        if self.warnings <= 10:
            sys.stderr.write("ISS warning: illegal instruction %08x at pc %08x (treated as NOP)\n"
                             % (insn, self.pc))
        return False

    def run(self, max_insns=DEFAULT_MAX_INSNS):
        try:
            while self.instret < max_insns:
                self.step()
        except StopSim as stop:
            return stop.status, stop.code
        return "TIMEOUT", 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("hex", help="memory image (.hex, one 32-bit word per line)")
    ap.add_argument("--log", help="commit log output file")
    ap.add_argument("--max-insns", type=int, default=DEFAULT_MAX_INSNS)
    ap.add_argument("--mem-base", type=lambda s: int(s, 0), default=0,
                    help="address of the first word of the image (default 0)")
    ap.add_argument("--tohost", type=lambda s: int(s, 0), default=TOHOST)
    ap.add_argument("--init-reg", action="append", default=[], metavar="xN=VALUE",
                    help="preset a register (used to mirror Spike's boot ROM state)")
    args = ap.parse_args(argv)

    mem = load_hex(args.hex)
    log = open(args.log, "w") if args.log else None
    cpu = RV32I(mem, log, base=args.mem_base, tohost=args.tohost)
    cpu.pc = args.mem_base
    for spec in args.init_reg:
        reg, val = spec.split("=")
        cpu.x[int(reg.lstrip("x"))] = int(val, 0) & MASK32
    cpu.x[0] = 0
    status, code = cpu.run(args.max_insns)
    if log:
        log.close()
    print("ISS RESULT: %s tohost=0x%08x instret=%d" % (status, code, cpu.instret))
    if status == "FAIL":
        print("ISS FAIL: test number %d" % (code >> 1))
    return 0 if status == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
