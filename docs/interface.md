# Subsystem Interface Contract & Naming Specification

This document defines the frozen signal names, bit widths, control encodings, and stage prefixes for the **5-Stage Pipelined RISC-V (`RV32I`) Processor** so Front-End and Back-End RTL modules integrate cleanly.

## 1. Naming & Coding Rules
- **Allowed SystemVerilog subset:** `logic`, `always_ff`, `always_comb`, `assign`, `case` (no `interface`, `class`, or `package` constructs, keeping code compatible with `iverilog -g2012` and QuestaSim).
- **Clock & Reset:** Single clock `clk` and synchronous active-high reset `rst` (`pc = 32'd0` on reset).
- **Stage Prefixes:** Internal/stage signals use `if_`, `id_`, `ex_`, `mem_`, or `wb_` matching their stage. Pipeline register outputs use the prefix of the **downstream stage** they feed (e.g., `if_id_*` or `id_instr`, `id_ex_*` or `ex_alu_ctrl`).
- **NOP & Bubble Rules:**
  - Architectural NOP instruction: `32'h00000013` (`addi x0, x0, 0`).
  - Pipeline bubble: Clears `reg_write`, `mem_read`, `mem_write`, `branch`, `jump`, `jalr` to `0` and sets `valid = 1'b0`.
- **Simulation Halt:** Writing `1` to byte address `32'h000007FC` (`sw x5, 0x7FC(x0)`) followed by an infinite loop (`done: j done`) signals the testbench to finish and check memory.

---

## 2. Shared Control Encodings

### `alu_ctrl[3:0]`
| Value | Operation | Notes |
| :--- | :--- | :--- |
| `4'b0000` | `ADD` | Also used for `lw`, `sw`, `jalr`, `lui`, `auipc` |
| `4'b0001` | `SUB` | R-type `funct3 == 3'b000 && funct7[5] == 1'b1` |
| `4'b0010` | `AND` | Bitwise AND / `andi` |
| `4'b0011` | `OR` | Bitwise OR / `ori` |
| `4'b0100` | `XOR` | Bitwise XOR / `xori` |
| `4'b0101` | `SLL` | Shift left logical / `slli` |
| `4'b0110` | `SRL` | Shift right logical / `srli` (`funct7[5] == 1'b0`) |
| `4'b0111` | `SRA` | Shift right arithmetic / `srai` (`funct7[5] == 1'b1`) |
| `4'b1000` | `SLT` | Signed set-less-than / `slti` |
| `4'b1001` | `SLTU` | Unsigned set-less-than / `sltiu` |

### Mux & Predictor Encodings
- `result_src[1:0]`: `2'b00` = ALU result, `2'b01` = Data memory read data, `2'b10` = `pc_plus4` (`PC + 4`)
- `alu_a_sel[1:0]`: `2'b00` = `rs1` operand, `2'b01` = `PC`, `2'b10` = `32'd0`
- `alu_src_b`: `1'b0` = register operand (`b_fwd` / `rs2_data`), `1'b1` = sign-extended immediate (`imm`)
- `fwd_a[1:0]`, `fwd_b[1:0]`: `2'b00` = ID/EX register operand, `2'b01` = MEM/WB `wb_data`, `2'b10` = EX/MEM forwarded value (`mem_fwd_data`)
- `BP_MODE[1:0]`: `2'd0` = No prediction (always `PC + 4`), `2'd1` = Static BTFN (`branch && imm[31]`), `2'd2` = 2-bit BHT + BTB

---

## 3. Pipeline Registers

### `IF/ID` (Owned by Front-End)
- `if_id_pc[31:0]`
- `if_id_instr[31:0]`
- `if_id_pred_taken` (1 bit)
- `if_id_pred_target[31:0]`
- `if_id_valid` (1 bit)

### `ID/EX` (Owned by Front-End)
- Data & addresses: `id_ex_pc[31:0]`, `id_ex_rs1_data[31:0]`, `id_ex_rs2_data[31:0]`, `id_ex_imm[31:0]`, `id_ex_rs1[4:0]`, `id_ex_rs2[4:0]`, `id_ex_rd[4:0]`, `id_ex_funct3[2:0]`
- Control signals: `id_ex_reg_write`, `id_ex_mem_read`, `id_ex_mem_write`, `id_ex_branch`, `id_ex_jump`, `id_ex_jalr`, `id_ex_alu_src_b`, `id_ex_result_src[1:0]`, `id_ex_alu_a_sel[1:0]`, `id_ex_alu_ctrl[3:0]`
- Prediction & status: `id_ex_pred_taken`, `id_ex_pred_target[31:0]`, `id_ex_valid`

### `EX/MEM` (Owned by Back-End)
- `ex_mem_alu_result[31:0]`
- `ex_mem_store_data[31:0]` (must receive forwarded `b_fwd`, not `alu_b`)
- `ex_mem_pc_plus4[31:0]`
- `ex_mem_rd[4:0]`
- `ex_mem_funct3[2:0]`
- `ex_mem_reg_write`, `ex_mem_mem_read`, `ex_mem_mem_write`, `ex_mem_result_src[1:0]`, `ex_mem_valid`

### `MEM/WB` (Owned by Back-End)
- `mem_wb_read_data[31:0]`
- `mem_wb_alu_result[31:0]`
- `mem_wb_pc_plus4[31:0]`
- `mem_wb_rd[4:0]`
- `mem_wb_reg_write`, `mem_wb_result_src[1:0]`, `mem_wb_valid`

---

## 4. Cross-Boundary Signals

| Signal(s) | Direction / Flow | Purpose |
| :--- | :--- | :--- |
| `wb_reg_write`, `wb_rd[4:0]`, `wb_data[31:0]` | WB → ID (`regfile.sv`) | Register file write-back and same-cycle internal WB-to-ID bypass |
| `ex_redirect`, `ex_redirect_pc[31:0]` | EX → IF (`pc_logic.sv`) & Hazard Unit | Branch/jump misprediction redirect and corrected next PC |
| `upd_en`, `upd_pc[31:0]`, `upd_taken`, `upd_target[31:0]` | EX → IF (`branch_predictor.sv`) | Updates BHT counter, BTB valid, tag, and target on branch resolution |
| `id_redirect`, `id_redirect_pc[31:0]` | ID → IF (`pc_logic.sv`) | Static BTFN redirect in `BP_MODE == 2'd1` (suppressed on stall/flush) |
| `stall_f`, `stall_d` | Hazard Unit → PC, `IF/ID` | Freezes IF and ID on load-use hazard (`stall_f = stall_d = load_use & ~ex_redirect`) |
| `flush_d` | Hazard Unit → `IF/ID` | Clears `IF/ID` on control-flow redirect (takes priority over `stall_d`) |
| `flush_e` | Hazard Unit → `ID/EX` | Inserts bubble into `ID/EX` on misprediction or load-use stall (`ex_redirect \| load_use`) |

---

## 5. Module Ownership & Test Split
- **Front-End (`rtl/`):** `pc_logic.sv`, `imem.sv`, `if_id.sv`, `control.sv`, `regfile.sv`, `immgen.sv`, `id_ex.sv`, `branch_predictor.sv`, and top-level integration `riscv_top.sv`.
- **Back-End & TB (`rtl/`, `tb/`):** `alu.sv`, `branch_cmp.sv`, `dmem.sv`, `ex_mem.sv`, `mem_wb.sv`, `forwarding_unit.sv`, `hazard_unit.sv`, and `tb/tb_top.sv`.
- **Test Ownership:** Front-End leads `T1`, `T2`, `T4`, `T5`, `T8`, `T9`; Back-End leads `T6`, `T7`, `T10`; `T3` is verified jointly.
```[cite: 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]

Once you push this file, your teammates can pull it with `pull_repo.bat` and build against the exact same signal names and bit widths[cite: 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24].
