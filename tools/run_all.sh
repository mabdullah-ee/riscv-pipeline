#!/usr/bin/env bash
# run_all.sh - Full regression suite for 5-Stage Pipelined RISC-V (RV32I) Processor
# Runs:
#   1. All 7 Back-End unit testbenches
#   2. Available T1-T10 RV32I tests across BP_MODE 0, 1, and 2
#   3. Cross-mode identical final dmem verification on T10 benchmark kernels
#   4. Automated CPI / Speedup / Accuracy table generation via tools/parse_results.py
#
# Usage:
#   bash tools/run_all.sh              # Auto-detect top-level integration vs back-end harness
#   bash tools/run_all.sh --top        # Force rtl/*.sv + tb/tb_top.sv
#   bash tools/run_all.sh --backend    # Force unit TBs + tb/tb_backend_integration.sv
#   bash tools/run_all.sh --waveforms  # Save VCD waveforms under docs/waveforms/

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

# Locate iverilog / vvp / python3 (supports Linux, macOS, WSL, and Windows oss-cad-suite)
if ! command -v iverilog >/dev/null 2>&1 && [ -d "/c/oss-cad-suite/bin" ]; then
    export PATH="/c/oss-cad-suite/bin:/c/oss-cad-suite/lib:${PATH}"
fi

IVERILOG="$(command -v iverilog || true)"
VVP="$(command -v vvp || true)"
PYTHON="$(command -v python3 || command -v python || true)"
if [ -z "${PYTHON}" ] && [ -x "/c/oss-cad-suite/lib/python3.exe" ]; then
    PYTHON="/c/oss-cad-suite/lib/python3.exe"
fi

if [ -z "${IVERILOG}" ] || [ -z "${VVP}" ]; then
    echo "ERROR: iverilog and vvp must be installed and on PATH." >&2
    exit 1
fi

RUN_MODE="auto"
SAVE_WAVES=0
for arg in "$@"; do
    case "$arg" in
        --top)       RUN_MODE="top" ;;
        --backend)   RUN_MODE="backend" ;;
        --waveforms) SAVE_WAVES=1 ;;
        -h|--help)
            sed -n '2,14p' "$0"
            exit 0
            ;;
        *)
            echo "ERROR: Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t riscv_reg)"
trap 'rm -rf "${TMP_DIR}"' EXIT

BENCH_LOG="${TMP_DIR}/bench_metrics.log"
: > "${BENCH_LOG}"

FAILURES=0
PASSES=0

echo "============================================================"
echo "  1. Unit Testbenches"
echo "============================================================"
UNIT_MODS=(alu branch_cmp dmem ex_mem mem_wb forwarding_unit hazard_unit branch_predictor)
for mod in "${UNIT_MODS[@]}"; do
    vvp_out="${TMP_DIR}/unit_${mod}.vvp"
    if "${IVERILOG}" -g2012 -Wall -o "${vvp_out}" "rtl/${mod}.sv" "tb/tb_${mod}.sv" && "${VVP}" "${vvp_out}"; then
        PASSES=$((PASSES + 1))
    else
        echo "FAIL: unit test tb_${mod}" >&2
        FAILURES=$((FAILURES + 1))
    fi
done
if "${IVERILOG}" -g2012 -Wall -o "${TMP_DIR}/unit_frontend.vvp" \
        rtl/pc_logic.sv rtl/imem.sv rtl/if_id.sv rtl/immgen.sv \
        rtl/control.sv rtl/regfile.sv rtl/id_ex.sv tb/tb_frontend.sv && \
        "${VVP}" "${TMP_DIR}/unit_frontend.vvp"; then
    PASSES=$((PASSES + 1))
else
    echo "FAIL: unit test tb_frontend" >&2
    FAILURES=$((FAILURES + 1))
fi
rm -f "${REPO_ROOT}/tb_fe_prog.hex"

# Auto-detect whether Person A's rtl/riscv_top.sv has been upgraded to the Section 7 contract
if [ "${RUN_MODE}" = "auto" ]; then
    if [ -f "rtl/riscv_top.sv" ] && [ -f "rtl/branch_predictor.sv" ] && grep -q "BP_MODE" "rtl/riscv_top.sv" && grep -q "dbg_pc" "rtl/riscv_top.sv"; then
        RUN_MODE="top"
    else
        RUN_MODE="backend"
        echo ""
        echo "NOTE: rtl/riscv_top.sv is not yet updated to the frozen Section 7 contract"
        echo "      (missing BP_MODE/dbg_pc or rtl/branch_predictor.sv)."
        echo "      Running full pipeline regression via tb/tb_backend_integration.sv."
    fi
fi

if [ "${RUN_MODE}" = "top" ]; then
    SIM_RTL=(rtl/*.sv tb/tb_top.sv)
else
    SIM_RTL=(
        rtl/pc_logic.sv rtl/imem.sv rtl/if_id.sv rtl/immgen.sv
        rtl/control.sv rtl/regfile.sv rtl/id_ex.sv
        rtl/alu.sv rtl/branch_cmp.sv rtl/dmem.sv rtl/ex_mem.sv
        rtl/mem_wb.sv rtl/forwarding_unit.sv rtl/hazard_unit.sv
        tb/tb_backend_integration.sv
    )
fi

echo ""
echo "============================================================"
echo "  2. Pipeline Regression Suite (mode: ${RUN_MODE})"
echo "============================================================"

shopt -s nullglob
HEX_FILES=(tests/t*.hex)
shopt -u nullglob

if [ ${#HEX_FILES[@]} -eq 0 ]; then
    echo "ERROR: No test hex files found matching tests/t*.hex" >&2
    exit 1
fi

mkdir -p docs/waveforms

for hex_path in "${HEX_FILES[@]}"; do
    base="$(basename "${hex_path}" .hex)"
    exp_path="tests/expected/${base}.txt"

    extra_plusargs=()
    if [ -f "${exp_path}" ]; then
        extra_plusargs+=("+EXP=${exp_path}")
    fi
    if [[ "${base}" == t03* ]] || [[ "${base}" == t04* ]] || [[ "${base}" == t09* ]]; then
        extra_plusargs+=("+EXPECT_STALLS=0")
    fi
    if [[ "${base}" == t05* ]]; then
        extra_plusargs+=("+EXPECT_STALLS=8")
    fi

    for mode in 0 1 2; do
        vvp_out="${TMP_DIR}/${base}_m${mode}.vvp"
        mem_dump="${TMP_DIR}/${base}_m${mode}.mem"
        run_log="${TMP_DIR}/${base}_m${mode}.log"

        wave_args=("+NODUMP")
        if [ "${SAVE_WAVES}" -eq 1 ]; then
            wave_args=("+VCD=docs/waveforms/${base}_mode${mode}.vcd")
        fi

        if ! "${IVERILOG}" -g2012 -DBP_MODE="2'd${mode}" -DHEX_FILE="\"${hex_path}\"" \
                -o "${vvp_out}" "${SIM_RTL[@]}"; then
            echo "FAIL: compile ${base} (BP_MODE=${mode})" >&2
            FAILURES=$((FAILURES + 1))
            continue
        fi

        if "${VVP}" "${vvp_out}" "${wave_args[@]}" "${extra_plusargs[@]}" "+DUMP_MEM=${mem_dump}" > "${run_log}" 2>&1; then
            cat "${run_log}"
            PASSES=$((PASSES + 1))
            metric_line="$(grep -E '^MODE=' "${run_log}" || true)"
            if [ -n "${metric_line}" ]; then
                echo "KERNEL=${base} ${metric_line}" >> "${BENCH_LOG}"
            fi
        else
            cat "${run_log}" >&2
            echo "FAIL: runtime ${base} (BP_MODE=${mode})" >&2
            FAILURES=$((FAILURES + 1))
        fi
    done

    # Cross-mode identical final memory verification across BP_MODE 0, 1, and 2
    if [ -f "${TMP_DIR}/${base}_m0.mem" ] && [ -f "${TMP_DIR}/${base}_m1.mem" ] && [ -f "${TMP_DIR}/${base}_m2.mem" ]; then
        if cmp -s "${TMP_DIR}/${base}_m0.mem" "${TMP_DIR}/${base}_m1.mem" && \
           cmp -s "${TMP_DIR}/${base}_m0.mem" "${TMP_DIR}/${base}_m2.mem"; then
            echo "PASS: ${base} final dmem identical across BP_MODE 0, 1, and 2"
        else
            echo "FAIL: ${base} final dmem differs across BP_MODE 0, 1, and 2!" >&2
            FAILURES=$((FAILURES + 1))
        fi
    fi
done

echo ""
echo "============================================================"
echo "  3. Performance Metrics Summary"
echo "============================================================"
if [ -n "${PYTHON}" ] && [ -s "${BENCH_LOG}" ]; then
    "${PYTHON}" tools/parse_results.py "${BENCH_LOG}"
else
    cat "${BENCH_LOG}"
fi

echo ""
echo "============================================================"
echo "  Regression Complete: ${PASSES} passed, ${FAILURES} failed"
echo "============================================================"
if [ "${FAILURES}" -ne 0 ]; then
    exit 1
fi
exit 0
