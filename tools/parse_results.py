#!/usr/bin/env python3
"""
parse_results.py - Parse testbench performance counter lines and compute
CPI, Speedup, Branch Accuracy, and Analytical CPI comparison tables.

Input line format (Spec Section 5.4, with optional leading KERNEL=<name>):
    [KERNEL=<name>] MODE=<m> CYCLES=<c> INSTR=<i> CPI=<x> BR=<b> MISP=<p> STALL=<s>

Usage:
    python3 tools/parse_results.py results.log
    cat results.log | python3 tools/parse_results.py [--csv out.csv]
"""
import argparse
import csv
import re
import sys
from collections import defaultdict
from pathlib import Path

MODE_NAMES = {
    0: "0 (None)",
    1: "1 (Static)",
    2: "2 (Dynamic)",
}

LINE_RE = re.compile(
    r"(?:KERNEL=(?P<kernel>\S+)\s+)?"
    r"MODE=(?P<mode>\d+)\s+"
    r"CYCLES=(?P<cycles>\d+)\s+"
    r"INSTR=(?P<instr>\d+)\s+"
    r"CPI=(?P<cpi>[0-9.]+)\s+"
    r"BR=(?P<br>\d+)\s+"
    r"MISP=(?P<misp>\d+)\s+"
    r"STALL=(?P<stall>\d+)"
)


def parse_lines(lines) -> list[dict]:
    records = []
    current_kernel = "benchmark"
    for raw in lines:
        # Allow optional section marker: "=== <kernel> ==="
        sec = re.match(r"^\s*===\s*(\S+)\s*===\s*$", raw)
        if sec:
            current_kernel = sec.group(1)
            continue
        m = LINE_RE.search(raw)
        if not m:
            continue
        kernel = m.group("kernel") or current_kernel
        mode = int(m.group("mode"))
        cycles = int(m.group("cycles"))
        instr = int(m.group("instr"))
        br = int(m.group("br"))
        misp = int(m.group("misp"))
        stall = int(m.group("stall"))
        cpi = (cycles / instr) if instr > 0 else 0.0
        # Spec Section 6.3 analytical CPI: 1 + load_use_freq*1 + misp_per_instr*2
        analytical_cpi = (1.0 + (stall / instr) + 2.0 * (misp / instr)) if instr > 0 else 0.0
        acc = (1.0 - (misp / br)) * 100.0 if (br > 0 and misp <= br) else None
        records.append({
            "kernel": kernel,
            "mode": mode,
            "mode_label": MODE_NAMES.get(mode, str(mode)),
            "cycles": cycles,
            "instr": instr,
            "cpi": cpi,
            "analytical_cpi": analytical_cpi,
            "br": br,
            "misp": misp,
            "accuracy": acc,
            "stall": stall,
        })
    return records


def attach_speedup(records: list[dict]) -> None:
    baseline_cycles: dict[str, int] = {}
    for rec in records:
        if rec["mode"] == 0:
            baseline_cycles[rec["kernel"]] = rec["cycles"]
    for rec in records:
        base = baseline_cycles.get(rec["kernel"])
        if base and rec["cycles"] > 0:
            rec["speedup"] = base / rec["cycles"]
        else:
            rec["speedup"] = None


def format_markdown_table(records: list[dict]) -> str:
    headers = [
        "Kernel",
        "BP_MODE",
        "Cycles",
        "Instr. Retired",
        "CPI",
        "Analytical CPI*",
        "Speedup vs M0",
        "Branches",
        "Mispredicts",
        "Accuracy",
        "Load-Use Stalls",
    ]
    rows = []
    for r in records:
        acc_s = f"{r['accuracy']:.1f}%" if r["accuracy"] is not None else "N/A"
        spd_s = f"{r['speedup']:.3f}x" if r["speedup"] is not None else "N/A"
        rows.append([
            r["kernel"],
            r["mode_label"],
            str(r["cycles"]),
            str(r["instr"]),
            f"{r['cpi']:.3f}",
            f"{r['analytical_cpi']:.3f}",
            spd_s,
            str(r["br"]),
            str(r["misp"]),
            acc_s,
            str(r["stall"]),
        ])

    widths = [max(len(h), *(len(row[i]) for row in rows)) for i, h in enumerate(headers)]
    sep = "| " + " | ".join("-" * w for w in widths) + " |"
    hdr = "| " + " | ".join(h.ljust(widths[i]) for i, h in enumerate(headers)) + " |"
    body = [
        "| " + " | ".join(row[i].ljust(widths[i]) for i, _ in enumerate(headers)) + " |"
        for row in rows
    ]
    note = (
        "\n*Analytical CPI = 1 + (load_use_stalls / instr_ret) + 2*(mispredicts / instr_ret) "
        "(excludes Mode 1 1-cycle ID taken-branch bubbles and pipeline fill).\n"
        "Note: Accuracy is shown as N/A when BR=0 or when MISP > BR due to unconditional jal/jalr redirects."
    )
    return "\n".join([hdr, sep, *body, note])


def write_csv(records: list[dict], path: Path) -> None:
    fieldnames = [
        "kernel", "mode", "mode_label", "cycles", "instr", "cpi",
        "analytical_cpi", "speedup", "br", "misp", "accuracy", "stall",
    ]
    with path.open("w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames)
        writer.writeheader()
        for r in records:
            row = dict(r)
            row["cpi"] = f"{r['cpi']:.4f}"
            row["analytical_cpi"] = f"{r['analytical_cpi']:.4f}"
            row["speedup"] = f"{r['speedup']:.4f}" if r["speedup"] is not None else ""
            row["accuracy"] = f"{r['accuracy']:.2f}" if r["accuracy"] is not None else ""
            writer.writerow(row)


def main() -> int:
    parser = argparse.ArgumentParser(description="Parse RISC-V pipeline performance metrics.")
    parser.add_argument("files", nargs="*", type=Path, help="Log files to parse (defaults to stdin)")
    parser.add_argument("--csv", type=Path, default=None, help="Optional CSV export path")
    args = parser.parse_args()

    lines = []
    if args.files:
        for p in args.files:
            if not p.is_file():
                print(f"ERROR: File not found: {p}", file=sys.stderr)
                return 1
            lines.extend(p.read_text(encoding="utf-8-sig").splitlines())
    else:
        lines = sys.stdin.read().splitlines()

    records = parse_lines(lines)
    if not records:
        print("ERROR: No MODE=... performance summary lines found.", file=sys.stderr)
        return 1

    attach_speedup(records)
    print(format_markdown_table(records))
    if args.csv is not None:
        write_csv(records, args.csv)
        print(f"\nWrote CSV metrics -> {args.csv}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
