# 5-Stage Pipelined RISC-V (RV32I) Processor

Synthesizable 32-bit, 5-stage pipelined RV32I processor in SystemVerilog with hardware hazard resolution, parameterized dynamic branch prediction, and an automated QuestaSim verification suite.

## Architecture Overview

A classic five-stage (`IF` → `ID` → `EX` → `MEM` → `WB`) RISC-V processor partitioned cleanly across the `ID/EX` boundary for parallel front-end and back-end development, verified in QuestaSim 2023.3 with strict SystemVerilog compatibility for Icarus Verilog (`iverilog -g2012`) and Lattice iCE40UP5K FPGA synthesis.

- **Datapath & ISA**: Core RV32I R-type and I-type ALU operations, word-aligned `lw`/`sw`, all six conditional branches (`beq`, `bne`, `blt`, `bge`, `bltu`, `bgeu`), `jal`/`jalr`, `lui`, and `auipc` across synchronous pipeline registers (`IF/ID`, `ID/EX`, `EX/MEM`, `MEM/WB`).
- **Hazard Resolution**: Full EX/MEM and MEM/WB data forwarding (feeding the ALU, branch comparator, JALR target adder, and store-data path), internal WB-to-ID register file bypass, opcode-gated 1-cycle load-use stall insertion (`id_uses_rs1`/`id_uses_rs2`), `x0` immutability, and EX-stage redirect/flush arbitration.
- **Branch Prediction (`BP_MODE`)**: Parameterized across Mode `0` (always not-taken baseline), Mode `1` (static BTFN in ID), and Mode `2` (32-entry 2-bit saturating BHT + full-PC-tag BTB in IF), evaluated with built-in cycle, retired-instruction, mispredict, and stall counters.

## Repository Structure

- `rtl/` — 16 SystemVerilog modules: `alu.sv`, `branch_cmp.sv`, `branch_predictor.sv`, `control.sv`, `dmem.sv`, `ex_mem.sv`, `forwarding_unit.sv`, `hazard_unit.sv`, `id_ex.sv`, `if_id.sv`, `imem.sv`, `immgen.sv`, `mem_wb.sv`, `pc_logic.sv`, `regfile.sv`, and `riscv_top.sv`[cite: 1].
- `tb/` — Unit testbenches and top-level regression harnesses.
- `tools/` — Regression and debug scripts (`run_all_questa.ps1`, `run_all.sh`, `wave_debug.do`).
- `docs/waveforms/` — Saved charts and waveform captures (`chart_cpi_comparison.png`, `chart_cycles_mispredicts_stacked.png`, `chart_speedup_vs_m0.png`, `chart_verification_matrix.png`, `wf_branch_mispredict_flush.png`, `wf_forwarding_ex_mem.png`, `wf_load_use_stall.png`, `wf_x0_imutability.png`)[cite: 2].

## Documentation

Architectural specifications and interface contracts are located in [`docs/`](docs/):

- [`5-Stage Pipelined RISC-V Processor Specification.pdf`](docs/5-Stage%20Pipelined%20RISC-V%20Processor%20Specification.pdf) — Complete microarchitecture, hazard timing, branch predictor, and verification specification.
- [`Subsystem Interface Contract & Naming Specification.pdf`](docs/Subsystem%20Interface%20Contract%20&%20Naming%20Specification.pdf) — Frozen Front-End / Back-End interface contract, file-path ownership, and boundary/top-level module port lists.

## Verification & Simulation

### QuestaSim (Windows PowerShell — Verified 53/53 PASS, 0 Errors, 0 Warnings)

- **Breakdown**: 9 unit testbenches, 33 full-pipeline matrix runs (`T1–T10` across `BP_MODE` 0/1/2), and 11 SHA-256 cross-mode parity checks over final architectural state (`x0–x31` and `DMEM`).

```powershell
# Run all 9 unit testbenches + T1–T10 × BP_MODE 0/1/2 regression with cross-mode parity checks
powershell -ExecutionPolicy Bypass -File tools/run_all_questa.ps1

# Optional: also save VCD waveforms into docs/waveforms/ for report/viva screenshots
powershell -ExecutionPolicy Bypass -File tools/run_all_questa.ps1 -Waveforms

# Run a single testbench configuration
vlog -sv -lint "+define+BP_MODE=2'd2" '+define+HEX_FILE=\"tests/t10_bench_k2.hex\"' rtl/*.sv tb/tb_top.sv
vsim -c -voptargs="+acc" -do "run -all; quit -f" tb_top "+EXP=tests/expected/t10_bench_k2.txt" "+VCD=dump.vcd"
