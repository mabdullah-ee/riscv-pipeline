# T8: x0 Immutability, Forward-to-x0 Suppression, Back-to-Back Chains, Load->Branch & JAL/JALR
# Venus-compatible (.text only, base address 0x00000000).
.text
    # 1. x0 immutability & forward-to-x0 suppression across ALU, LUI, AUIPC, LW, JAL, JALR
    addi x1, x0, 0x123
    sw   x1, 0x40(x0)        # dmem[0x40] = 0x123 (non-zero word)

    addi x0, x0, 999         # attempt ALU write to x0
    add  x2, x0, x0          # immediate consumer: must read 0 (NOT 999)
    lui  x0, 0xABCDE         # attempt LUI write to x0
    or   x3, x0, x0          # immediate consumer: must read 0
    auipc x0, 0x00001        # attempt AUIPC write to x0
    xor  x4, x0, x0          # immediate consumer: must read 0
    lw   x0, 0x40(x0)        # attempt LW write to x0 (must NOT stall or forward!)
    add  x5, x0, x0          # immediate consumer: must read 0
    jal  x0, after_jal_x0    # link to x0 must stay 0
    addi x29, x0, 99         # POISON
after_jal_x0:
    add  x6, x0, x0          # must read 0
    sw   x2, 0(x0)           # dmem[0x00] = 0
    sw   x3, 4(x0)           # dmem[0x04] = 0
    sw   x4, 8(x0)           # dmem[0x08] = 0
    sw   x5, 12(x0)          # dmem[0x0C] = 0
    sw   x6, 16(x0)          # dmem[0x10] = 0

    # 2. Back-to-back dependent ALU chain (0 NOPs)
    addi x7,  x0, 7          # 7
    add  x8,  x7, x7         # 14
    sub  x9,  x8, x7         # 7
    slli x10, x9, 3          # 56 (0x38)
    xor  x11, x10, x8        # 56 ^ 14 = 54 (0x36)
    addi x12, x11, -100      # 54 - 100 = -46 (0xFFFFFFD2)
    srai x13, x12, 1         # -23 (0xFFFFFFE9)
    slt  x14, x13, x11       # (-23 < 54) = 1
    sw   x13, 20(x0)         # dmem[0x14] = 0xFFFFFFE9
    sw   x14, 24(x0)         # dmem[0x18] = 0x00000001

    # 3. Branch right after load (signed BLT taken + BNE not-taken)
    sw   x13, 0x44(x0)       # dmem[0x44] = -23
    lw   x15, 0x44(x0)
    blt  x15, x7, br_load_ok # load-use stall + taken (-23 < 7)
    addi x29, x0, 88         # POISON
    sw   x29, 0x60(x0)       # POISON
br_load_ok:
    lw   x16, 0x44(x0)
    bne  x16, x13, br_fail   # load-use stall + not-taken (-23 != -23 false)

    # 4. Jump-and-link subroutine call and JALR return sequence
    addi x17, x0, 10
    jal  x1, fn_double_plus1 # x17 = 10 -> 21 -> call again -> 43
    jal  x1, fn_double_plus1
    sw   x17, 28(x0)         # dmem[0x1C] = 43 (0x2B)
    sw   x29, 32(x0)         # dmem[0x20] = 0 (no poison)
    j    t8_halt

fn_double_plus1:
    add  x17, x17, x17       # x17 = 2 * x17
    addi x17, x17, 1         # x17 = 2 * x17 + 1
    jalr x0, 0(x1)           # return to caller
    addi x29, x0, 77         # POISON

br_fail:
    addi x29, x0, 66
    sw   x29, 32(x0)

t8_halt:
    # Simulation halt convention
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
