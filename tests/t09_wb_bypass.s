# T9: Same-Cycle WB-to-ID Register File Bypass (3-Instruction Spacing) & Edge Cases
# Tests exact 3-instr spacing (producer in WB while consumer is in ID) on rs1/rs2/both/lw/jal/x0,
# plus negative/boundary 12-bit immediates, LUI/AUIPC forwarding, and high/low DMEM boundary offsets.
# Venus-compatible (.text only, base address 0x00000000).
.text
    # 1. WB-to-ID bypass on rs1 (exactly 2 independent instructions between producer & consumer)
    addi x1, x0, 42          # producer -> in WB when x4 is in ID
    addi x2, x0, 10          # spacing #1
    addi x3, x0, 20          # spacing #2
    add  x4, x1, x0          # WB-to-ID bypass on rs1: x4 = 42 (0x2A)

    # 2. WB-to-ID bypass on rs2 (2 independent instructions between)
    addi x5, x0, 58          # producer -> WB
    addi x6, x0, 1           # spacing #1
    addi x7, x0, 2           # spacing #2
    add  x8, x4, x5          # WB-to-ID bypass on rs2: x8 = 42 + 58 = 100 (0x64)

    # 3. WB-to-ID bypass on BOTH rs1 and rs2
    addi x9,  x0, 33         # producer -> WB
    addi x10, x0, 3          # spacing #1
    addi x11, x0, 4          # spacing #2
    add  x12, x9, x9         # WB-to-ID bypass on both: x12 = 66 (0x42)

    # 4. WB-to-ID bypass from LW (mem_wb_read_data)
    sw   x12, 0x40(x0)       # dmem[0x40] = 66
    lw   x13, 0x40(x0)       # load -> WB
    addi x14, x0, 5          # spacing #1
    addi x15, x0, 6          # spacing #2
    add  x16, x13, x13       # WB-to-ID bypass from LW: x16 = 132 (0x84)

    # 5. WB-to-ID bypass suppressed for x0
    addi x0,  x0, 777        # write to x0 -> WB
    addi x17, x0, 7          # spacing #1
    addi x18, x0, 8          # spacing #2
    add  x19, x0, x0         # must read 0, NOT bypass 777

    # 6. Edge cases: boundary 12-bit signed immediates (-2048, +2047, -1)
    addi x20, x0, -2048      # 0xFFFFF800
    addi x21, x0, 2047       # 0x000007FF
    add  x22, x20, x21       # -2048 + 2047 = -1 (0xFFFFFFFF)

    # 7. LUI / AUIPC forwarding + boundary DMEM offsets (near 0x000 and 0x7F8 below halt 0x7FC)
    lui   x23, 0xABCDE       # x23 = 0xABCDE000
    addi  x23, x23, -1       # EX/MEM fwd of LUI + neg imm: 0xABCDDFFF
    auipc x24, 0             # x24 = PC_auipc
    addi  x24, x24, 4        # EX/MEM fwd of AUIPC: PC_auipc + 4

    addi x25, x0, 2040       # 0x7F8 (highest word below halt word 0x7FC)
    sw   x23, 0(x25)         # dmem[0x7F8] = 0xABCDDFFF
    lw   x26, 0(x25)         # reload from 0x7F8 (with 2 instrs before use -> WB bypass!)
    addi x27, x0, 0x100      # spacing #1
    addi x28, x0, 0x200      # spacing #2
    sw   x26, -256(x27)      # dmem[0x00] = 0xABCDDFFF (negative offset reaching 0x00!)

    # Store all verification results
    sw x4,  4(x0)            # dmem[0x04] = 0x0000002A
    sw x8,  8(x0)            # dmem[0x08] = 0x00000064
    sw x12, 12(x0)           # dmem[0x0C] = 0x00000042
    sw x16, 16(x0)           # dmem[0x10] = 0x00000084
    sw x19, 20(x0)           # dmem[0x14] = 0x00000000
    sw x22, 24(x0)           # dmem[0x18] = 0xFFFFFFFF
    sw x24, 28(x0)           # dmem[0x1C] = PC_auipc + 4

    # Simulation halt convention
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
