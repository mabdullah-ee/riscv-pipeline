# Verification Waveforms & Full T1–T10 Benchmark Metrics

## 1. Verified Full-Suite Performance Summary (`BP_MODE` 0 vs 1 vs 2)

Measured across the integrated `riscv_top` (`tb/tb_top.sv`) using `bash tools/run_all.sh` (**42/42 PASS**, 0 failures, plus **11/11** bit-exact cross-mode DMEM + RegFile parity checks; also verified **53/53 PASS** in QuestaSim 2023.3):

| Kernel | BP_MODE | Cycles | Instr. Retired | CPI | Analytical CPI* | Speedup vs M0 | Branches | Mispredicts | Accuracy | Load-Use Stalls |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `t01_alu` | 0 (None) | 78 | 74 | 1.054 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t01_alu` | 1 (Static) | 78 | 74 | 1.054 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t01_alu` | 2 (Dynamic) | 78 | 74 | 1.054 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t02_mem` | 0 (None) | 74 | 70 | 1.057 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t02_mem` | 1 (Static) | 74 | 70 | 1.057 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t02_mem` | 2 (Dynamic) | 74 | 70 | 1.057 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t03_fwd_ex` | 0 (None) | 27 | 23 | 1.174 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t03_fwd_ex` | 1 (Static) | 27 | 23 | 1.174 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t03_fwd_ex` | 2 (Dynamic) | 27 | 23 | 1.174 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t04_fwd_mem` | 0 (None) | 42 | 38 | 1.105 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t04_fwd_mem` | 1 (Static) | 42 | 38 | 1.105 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t04_fwd_mem` | 2 (Dynamic) | 42 | 38 | 1.105 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t05_load_use` | 0 (None) | 56 | 38 | 1.474 | 1.368 | 1.000x | 2 | 3 | N/A | 8 |
| `t05_load_use` | 1 (Static) | 56 | 38 | 1.474 | 1.368 | 1.000x | 2 | 3 | N/A | 8 |
| `t05_load_use` | 2 (Dynamic) | 56 | 38 | 1.474 | 1.368 | 1.000x | 2 | 3 | N/A | 8 |
| `t06_branch` | 0 (None) | 91 | 59 | 1.542 | 1.475 | 1.000x | 21 | 14 | 33.3% | 0 |
| `t06_branch` | 1 (Static) | 89 | 59 | 1.508 | 1.373 | 1.022x | 21 | 11 | 47.6% | 0 |
| `t06_branch` | 2 (Dynamic) | 89 | 59 | 1.508 | 1.441 | 1.022x | 21 | 13 | 38.1% | 0 |
| `t07_jump` | 0 (None) | 46 | 29 | 1.586 | 1.448 | 1.000x | 0 | 6 | N/A | 1 |
| `t07_jump` | 1 (Static) | 46 | 29 | 1.586 | 1.448 | 1.000x | 0 | 6 | N/A | 1 |
| `t07_jump` | 2 (Dynamic) | 46 | 29 | 1.586 | 1.448 | 1.000x | 0 | 6 | N/A | 1 |
| `t08_x0_hazard` | 0 (None) | 65 | 45 | 1.444 | 1.356 | 1.000x | 2 | 7 | N/A | 2 |
| `t08_x0_hazard` | 1 (Static) | 65 | 45 | 1.444 | 1.356 | 1.000x | 2 | 7 | N/A | 2 |
| `t08_x0_hazard` | 2 (Dynamic) | 65 | 45 | 1.444 | 1.356 | 1.000x | 2 | 7 | N/A | 2 |
| `t09_wb_bypass` | 0 (None) | 46 | 42 | 1.095 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t09_wb_bypass` | 1 (Static) | 46 | 42 | 1.095 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t09_wb_bypass` | 2 (Dynamic) | 46 | 42 | 1.095 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t10_bench_k1` | 0 (None) | 810 | 508 | 1.594 | 1.587 | 1.000x | 200 | 149 | 25.5% | 0 |
| `t10_bench_k1` | 1 (Static) | 713 | 508 | 1.404 | 1.201 | 1.136x | 200 | 51 | 74.5% | 0 |
| `t10_bench_k1` | 2 (Dynamic) | 616 | 508 | 1.213 | 1.205 | 1.315x | 200 | 52 | 74.0% | 0 |
| `t10_bench_k2` | 0 (None) | 1194 | 864 | 1.382 | 1.377 | 1.000x | 120 | 108 | 10.0% | 110 |
| `t10_bench_k2` | 1 (Static) | 1110 | 864 | 1.285 | 1.155 | 1.076x | 120 | 12 | 90.0% | 110 |
| `t10_bench_k2` | 2 (Dynamic) | 1008 | 864 | 1.167 | 1.162 | 1.185x | 120 | 15 | 87.5% | 110 |

*\*Analytical CPI = `1 + (load_use_stalls / instr_ret) + 2*(mispredicts / instr_ret)` (excludes Mode 1 1-cycle ID taken-branch bubbles and the 4-cycle pipeline fill). Accuracy is shown as `N/A` when `BR=0` or when `MISP > BR` due to unconditional `jal`/`jalr` redirects.*

All 11 test programs produce bit-for-bit identical final `dmem` and register file images across `BP_MODE` 0, 1, and 2, matching the independent golden RV32I ISA model:
- `t10_bench_k1`: `dmem[0x00] = 0x00000992` (`2450`), `dmem[0x04] = 100`, `dmem[0x08] = 50`.
- `t10_bench_k2`: `dmem[0x00] = 0x000017A2` (`6050`), `dmem[0x04] = 10`, `dmem[0x08] = 100`, with exact `110` load-use stalls (`10` outer + `100` inner) and 2-bit counter hysteresis keeping inner loop-back exits to 1 mispredict per outer iteration.

## 2. Inspecting Generated VCD Waveforms in GTKWave

Note that `.vcd` files are ignored by `.gitignore`; regenerate all waveforms locally anytime with:

```bash
bash tools/run_all.sh --waveforms
gtkwave docs/waveforms/t10_bench_k2_mode2.vcd
```

Recommended core trace signals (Spec Section 6.1):
- **Fetch / Decode**: `if_pc`, `if_instr`, `id_pc`, `id_instr`, `id_valid`, `id_redirect`
- **Forwarding & Execute**: `ex_pc`, `ex_rs1`, `ex_rs2`, `ex_rd`, `fwd_a`, `fwd_b`, `a_fwd`, `b_fwd`, `ex_alu_result`, `ex_cmp_taken`, `ex_redirect`, `ex_redirect_pc`
- **Hazard Control**: `u_hazard_unit.load_use`, `stall_f`, `stall_d`, `flush_d`, `flush_e`
- **Memory & Write-Back**: `ex_mem_alu_result`, `ex_mem_store_data`, `ex_mem_mem_write`, `wb_rd`, `wb_data`, `wb_reg_write`, `mem_wb_valid`, `halt_flag`
