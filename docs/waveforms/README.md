# Back-End Verification Waveforms & Benchmark Metrics (Member B)

## 1. Verified Performance Summary (`BP_MODE` 0 vs 1 vs 2)

Measured using `bash tools/run_all.sh --waveforms` (combining Person A's unmodified Front-End RTL modules with all 7 Person B Back-End RTL modules and full EX-stage hazard/forwarding/redirect control):

| Kernel | BP_MODE | Cycles | Instr. Retired | CPI | Analytical CPI* | Speedup vs M0 | Branches | Mispredicts | Accuracy | Load-Use Stalls |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `t03_fwd_ex` | 0 (None) | 27 | 23 | 1.174 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t03_fwd_ex` | 1 (Static) | 27 | 23 | 1.174 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t03_fwd_ex` | 2 (Dynamic) | 27 | 23 | 1.174 | 1.000 | 1.000x | 0 | 0 | N/A | 0 |
| `t06_branch` | 0 (None) | 91 | 59 | 1.542 | 1.475 | 1.000x | 21 | 14 | 33.3% | 0 |
| `t06_branch` | 1 (Static) | 89 | 59 | 1.508 | 1.373 | 1.022x | 21 | 11 | 47.6% | 0 |
| `t06_branch` | 2 (Dynamic) | 89 | 59 | 1.508 | 1.441 | 1.022x | 21 | 13 | 38.1% | 0 |
| `t07_jump` | 0 (None) | 46 | 29 | 1.586 | 1.448 | 1.000x | 0 | 6 | N/A | 1 |
| `t07_jump` | 1 (Static) | 46 | 29 | 1.586 | 1.448 | 1.000x | 0 | 6 | N/A | 1 |
| `t07_jump` | 2 (Dynamic) | 46 | 29 | 1.586 | 1.448 | 1.000x | 0 | 6 | N/A | 1 |
| `t10_bench_k1` | 0 (None) | 810 | 508 | 1.594 | 1.587 | 1.000x | 200 | 149 | 25.5% | 0 |
| `t10_bench_k1` | 1 (Static) | 713 | 508 | 1.404 | 1.201 | 1.136x | 200 | 51 | 74.5% | 0 |
| `t10_bench_k1` | 2 (Dynamic) | 616 | 508 | 1.213 | 1.205 | 1.315x | 200 | 52 | 74.0% | 0 |
| `t10_bench_k2` | 0 (None) | 1194 | 864 | 1.382 | 1.377 | 1.000x | 120 | 108 | 10.0% | 110 |
| `t10_bench_k2` | 1 (Static) | 1110 | 864 | 1.285 | 1.155 | 1.076x | 120 | 12 | 90.0% | 110 |
| `t10_bench_k2` | 2 (Dynamic) | 1008 | 864 | 1.167 | 1.162 | 1.185x | 120 | 15 | 87.5% | 110 |

*\*Analytical CPI = `1 + (load_use_stalls / instr_ret) + 2*(mispredicts / instr_ret)` (excludes Mode 1 1-cycle ID taken-branch bubbles and the 4-cycle pipeline fill).*

All five tests produce bit-for-bit identical final `dmem` images across `BP_MODE` 0, 1, and 2, matching the independent golden RV32I ISA model:
- `t10_bench_k1`: `dmem[0x00] = 0x00000992` (`2450`), `dmem[0x04] = 100`, `dmem[0x08] = 50`.
- `t10_bench_k2`: `dmem[0x00] = 0x000017A2` (`6050`), `dmem[0x04] = 10`, `dmem[0x08] = 100`, with exact `110` load-use stalls (`10` outer + `100` inner) and 2-bit counter hysteresis keeping inner loop-back exits to 1 mispredict per outer iteration.

## 2. Inspecting Generated VCD Waveforms in GTKWave

Note that `.vcd` files are ignored by `.gitignore`; regenerate all 15 waveforms locally anytime with:

```bash
bash tools/run_all.sh --waveforms
gtkwave docs/waveforms/t10_bench_k2_mode2.vcd
```

Recommended core trace signals (Spec Section 6.1):
- **Fetch / Decode**: `if_pc`, `if_instr`, `id_pc`, `id_instr`, `id_valid`, `id_redirect`
- **Forwarding & Execute**: `ex_pc`, `ex_rs1`, `ex_rs2`, `ex_rd`, `fwd_a`, `fwd_b`, `a_fwd`, `b_fwd`, `ex_alu_result`, `ex_cmp_taken`, `ex_redirect`, `ex_redirect_pc`
- **Hazard Control**: `u_hazard_unit.load_use`, `stall_f`, `stall_d`, `flush_d`, `flush_e`
- **Memory & Write-Back**: `ex_mem_alu_result`, `ex_mem_store_data`, `ex_mem_mem_write`, `wb_rd`, `wb_data`, `wb_reg_write`, `mem_wb_valid`, `halt_flag`
