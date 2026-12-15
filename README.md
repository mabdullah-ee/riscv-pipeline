# 5-Stage Pipelined RISC-V (RV32I) Processor

A synthesizable 32-bit, 5-stage pipelined RISC-V (`RV32I`) processor written in SystemVerilog, featuring hardware data forwarding, load-use hazard detection, and a parameterized branch predictor (No Prediction, Static BTFN, and 2-bit Dynamic BHT + BTB).

Developed for **EE426 Advanced Computer Architecture (Fall 2026)** at Ghulam Ishaq Khan Institute of Engineering Sciences and Technology (GIKI), following Harris & Harris, *Digital Design and Computer Architecture: RISC-V Edition* (Section 7.5).

## Team
* **Mohammad Abdullah** (2023324)
* **Hashim Gull** (2023232)
* **M Rayan Khan** (2023281)
* **Instructor:** Muhammad Irfan

## Architecture Highlights
* **Pipeline Stages:** `IF` → `ID` → `EX` → `MEM` → `WB` separated by synchronous pipeline registers (`IF/ID`, `ID/EX`, `EX/MEM`, `MEM/WB`).
* **ISA Subset:** Core RV32I R-type, I-type ALU, `lw`/`sw`, all 6 conditional branches (`beq`, `bne`, `blt`, `bge`, `bltu`, `bgeu`), `jal`/`jalr`, `lui`, and `auipc`.
* **Hazard Resolution:**
  * EX/MEM and MEM/WB forwarding paths to EX operands, branch comparator, JALR target adder, and store data.
  * 1-cycle load-use stall (`stall_f`, `stall_d`, `flush_e`).
  * Internal WB-to-ID register file bypass.
  * Priority rule: EX misprediction redirect overrides stalls.
* **Branch Prediction (`BP_MODE`):**
  * `0`: No prediction (always fetch `PC + 4`).
  * `1`: Static Backward-Taken / Forward-Not-Taken (BTFN) in ID.
  * `2`: 2-bit saturating BHT + full-PC-tag BTB in IF.

## Repository Layout
* `rtl/` — Synthesizable SystemVerilog modules (compatible with `iverilog -g2012` and QuestaSim).
* `tb/` — Self-checking top-level testbench (`tb_top.sv`) with performance counters and unit testbenches.
* `tests/` — RV32I assembly tests (`T1`–`T10`), Venus-assembled `.hex` images, and golden memory files (`expected/`).
* `tools/` — Hex formatting (`hexclean.py`), regression runner (`run_all.sh`), and CPI parser (`parse_results.py`).
* `docs/` — Project proposal, full specification, frozen interface contract (`interface.md`), and verified waveforms.

## Simulation & Verification Flow
1. Assemble RV32I `.s` tests (`.text` section only) using [Venus](https://venus.cs61c.org/).
2. Clean the hex output for `$readmemh`:
   ```bash
   python3 tools/hexclean.py tests/t01_alu.hex
