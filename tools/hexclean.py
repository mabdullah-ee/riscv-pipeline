#!/usr/bin/env python3
"""
hexclean.py - Clean Venus / assembler hex dumps for SystemVerilog $readmemh.

Converts raw hex dumps into one 8-digit lowercase hex word per line, stripping
comments, blank lines, address labels (e.g. '0x00000000:'), and '0x' prefixes.

Usage:
    python3 tools/hexclean.py tests/t01_alu.hex
    python3 tools/hexclean.py input.hex -o output.hex [--pad 1024]
"""
import argparse
import re
import sys
from pathlib import Path

HEX_WORD_RE = re.compile(r"^(?:0[xX])?([0-9a-fA-F]{1,8})$")
ADDR_PREFIX_RE = re.compile(r"^\s*(?:0[xX])?[0-9a-fA-F]+\s*:\s*")


def clean_hex_text(raw_text: str, pad_words: int = 0, pad_value: str = "00000013") -> list[str]:
    words: list[str] = []
    for lineno, raw_line in enumerate(raw_text.splitlines(), 1):
        # Strip '#' and '//' comments
        line = raw_line.split("#", 1)[0].split("//", 1)[0].strip()
        if not line:
            continue
        # Strip optional leading address prefix (e.g. "0x00000000: ...")
        line = ADDR_PREFIX_RE.sub("", line)
        for tok in line.split():
            m = HEX_WORD_RE.match(tok)
            if not m:
                raise ValueError(f"Line {lineno}: invalid 32-bit hex token '{tok}'")
            words.append(f"{int(m.group(1), 16):08x}")

    if pad_words > 0:
        if len(words) > pad_words:
            raise ValueError(f"Program has {len(words)} words, exceeding pad size {pad_words}")
        words.extend([pad_value.lower()] * (pad_words - len(words)))
    return words


def main() -> int:
    parser = argparse.ArgumentParser(description="Clean Venus hex dump for $readmemh.")
    parser.add_argument("input", type=Path, help="Input hex file (cleaned in-place if -o omitted)")
    parser.add_argument("-o", "--output", type=Path, default=None, help="Optional output path")
    parser.add_argument(
        "--pad",
        type=int,
        default=0,
        help="Optionally pad output to N words with NOP (00000013)",
    )
    args = parser.parse_args()

    if not args.input.is_file():
        print(f"ERROR: Input file not found: {args.input}", file=sys.stderr)
        return 1

    try:
        words = clean_hex_text(args.input.read_text(encoding="utf-8-sig"), pad_words=args.pad)
    except ValueError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    if not words:
        print(f"ERROR: No hex words found in {args.input}", file=sys.stderr)
        return 1

    dst = args.output if args.output is not None else args.input
    dst.write_text("\n".join(words) + "\n", encoding="utf-8")
    print(f"Cleaned {len(words)} words -> {dst}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
