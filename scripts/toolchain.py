"""toolchain.py - locate a RISC-V GCC and build tests into .hex images."""
import os
import shutil
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COMMON = os.path.join(ROOT, "tests", "common")
PREFIXES = ["riscv64-unknown-elf-", "riscv32-unknown-elf-", "riscv64-elf-",
            "riscv-none-elf-", "riscv-none-embed-"]
ARCH = ["-march=rv32i", "-mabi=ilp32"]


def prefix():
    env = os.environ.get("RISCV_PREFIX")
    if env:
        return env
    for p in PREFIXES:
        if shutil.which(p + "gcc"):
            return p
    raise SystemExit("No RISC-V GCC found (tried %s); set RISCV_PREFIX" % ", ".join(PREFIXES))


def run(cmd):
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode:
        raise RuntimeError("command failed: %s\n%s" % (" ".join(cmd), r.stdout))


def build(sources, out_base, include=(), cflags=(), linker=None):
    """Compile+link sources into out_base.elf/.bin/.hex/.dis; returns hex path."""
    p = prefix()
    ld = linker or os.path.join(COMMON, "link.ld")
    os.makedirs(os.path.dirname(out_base), exist_ok=True)
    elf, binf, hexf = out_base + ".elf", out_base + ".bin", out_base + ".hex"
    cmd = [p + "gcc"] + ARCH + ["-nostdlib", "-nostartfiles", "-static", "-T", ld,
                                "-Wl,--no-relax", "-I", COMMON]
    for inc in include:
        cmd += ["-I", inc]
    cmd += list(cflags) + list(sources) + ["-o", elf]
    run(cmd)
    run([p + "objcopy", "-O", "binary", elf, binf])
    run(["python3", os.path.join(ROOT, "scripts", "hex_convert.py"), binf, hexf])
    with open(out_base + ".dis", "w") as fh:
        subprocess.run([p + "objdump", "-d", "-M", "no-aliases,numeric", elf], stdout=fh, text=True)
    return hexf
