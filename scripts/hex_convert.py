#!/usr/bin/env python3
"""hex_convert.py - flat binary (objcopy -O binary, linked at 0x0) -> $readmemh hex.

Emits one little-endian 32-bit word per line, padded with zeros to the full
64 KiB RAM (16384 words) so $readmemh initialises every location.
"""
import argparse
import sys

def convert(bin_path, hex_path, words=16384):
    data = open(bin_path, "rb").read()
    if len(data) > words * 4:
        sys.exit("hex_convert: image (%d bytes) larger than memory (%d bytes)" % (len(data), words * 4))
    data += b"\0" * (words * 4 - len(data))
    with open(hex_path, "w") as out:
        for i in range(0, len(data), 4):
            out.write("%08x\n" % int.from_bytes(data[i:i + 4], "little"))

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("bin")
    ap.add_argument("hex")
    ap.add_argument("--words", type=int, default=16384)
    a = ap.parse_args()
    convert(a.bin, a.hex, a.words)
