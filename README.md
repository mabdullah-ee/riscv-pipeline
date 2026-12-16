# 5-Stage Pipelined RISC-V (RV32I) Processor

Synthesizable 32-bit, 5-stage pipelined RV32I processor in SystemVerilog with hardware hazard resolution and dynamic branch prediction.

## Architecture Overview

A classic five-stage (`IF` → `ID` → `EX` → `MEM` → `WB`) RISC-V processor partitioned cleanly across the `ID/EX` boundary for parallel front-end and back-end development, targeting Icarus Verilog (`iverilog -g2012`), QuestaSim, and optional Lattice iCE40UP5K FPGA synthesis.

- **Datapath & ISA**: Core RV32I R-type and I-type ALU operations, word-aligned `lw`/`sw`, all six conditional branches, `jal`/`jalr`, `lui`, and `auipc` across synchronous pipeline registers (`IF/ID`, `ID/EX`, `EX/MEM`, `MEM/WB`).
- **Hazard Resolution**: Full EX/MEM and MEM/WB data forwarding (feeding the ALU, branch comparator, JALR target adder, and store-data path), internal WB-to-ID register file bypass, 1-cycle load-use stall insertion, and EX-stage redirect/flush arbitration.
- **Branch Prediction (`BP_MODE`)**: Parameterized across Mode `0` (no prediction), Mode `1` (static BTFN in ID), and Mode `2` (32-entry 2-bit saturating BHT + full-PC-tag BTB in IF), evaluated with built-in cycle, retired-instruction, mispredict, and stall counters.

## Documentation

Architectural specifications and interface contracts are located in [`docs/`](docs/):

- [`5-Stage Pipelined RISC-V Processor Specification.pdf`](docs/5-Stage%20Pipelined%20RISC-V%20Processor%20Specification.pdf) — Complete microarchitecture, hazard timing, branch predictor, and verification specification.
- [`interface.pdf`](docs/interface.pdf) — Frozen Front-End / Back-End interface contract, file-path ownership, and boundary/top-level module port lists.
- [`interface.md`](docs/interface.md) — Markdown reference of the frozen Front-End / Back-End pipeline register fields and cross-boundary control signals.

## Verification & Simulation

Assemble `.s` tests in Venus (`.text` section only), format the hex image, and run simulation or full regression across all prediction modes:

```bash
python3 tools/hexclean.py tests/t01_alu.hex             # Clean Venus hex output for $readmemh
iverilog -g2012 -o sim rtl/*.sv tb/tb_top.sv && vvp sim # Compile and run self-checking testbench
bash tools/run_all.sh                                   # Run T1–T10 regression across BP_MODE 0, 1, and 2
gtkwave dump.vcd                                        # Inspect pipeline and hazard waveforms
