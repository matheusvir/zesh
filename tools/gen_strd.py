#!/usr/bin/env python3
"""Emit ZEPA assembly that materializes static bytes with aligned STRD words.

The assembler has no data directive (contracts.md 5.4), so static text is
written at runtime, one 32-bit little-endian word per STRD. ASCII keeps both
16-bit halves below 0x8000, so MV loads them without sign extension.

Generated code expects W1 = 16 and clobbers W2 and W3.

Usage:
  tools/gen_strd.py ADDR (--file PATH | --text TEXT) [--prefixed] [--nul]

  ADDR        4-aligned destination, at most 0x7FFC (hex or decimal)
  --prefixed  store the byte count at ADDR and the bytes at ADDR+4
              (length-prefixed buffer, contracts.md 3.2)
  --nul       append one NUL byte (C string)
--text accepts \\n escapes. The last word is zero padded.
"""
import argparse
import sys


def words(data):
    data = data + b"\0" * (-len(data) % 4)
    for i in range(0, len(data), 4):
        yield int.from_bytes(data[i:i + 4], "little")


def emit(addr, value):
    lo, hi = value & 0xFFFF, value >> 16
    if lo >= 0x8000 or hi >= 0x8000:
        sys.exit(f"word 0x{value:08X} at 0x{addr:04X} needs bit 15 clear in both halves")
    out = []
    if hi:
        out += [f"    MV W2, #0x{hi:04X}", "    SHL W2, W2, W1"]
        if lo:
            out += [f"    MV W3, #0x{lo:04X}", "    OR W2, W2, W3"]
    else:
        out.append(f"    MV W2, #0x{lo:04X}")
    out.append(f"    STRD W2, #0x{addr:04X}")
    return out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("addr", type=lambda s: int(s, 0))
    src = p.add_mutually_exclusive_group(required=True)
    src.add_argument("--file")
    src.add_argument("--text")
    p.add_argument("--prefixed", action="store_true")
    p.add_argument("--nul", action="store_true")
    a = p.parse_args()

    if a.file:
        with open(a.file, "rb") as f:
            data = f.read()
    else:
        data = a.text.replace("\\n", "\n").encode("ascii")
    if any(b >= 0x80 for b in data):
        sys.exit("only ASCII text is supported")
    if a.nul:
        data += b"\0"

    addr = a.addr
    if addr % 4:
        sys.exit("ADDR must be 4-aligned")
    lines = []
    if a.prefixed:
        lines += emit(addr, len(data))
        addr += 4
    for w in words(data):
        lines += emit(addr, w)
        addr += 4
    if addr - 4 > 0x7FFC:
        sys.exit("block ends above 0x7FFF")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
