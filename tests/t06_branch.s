# T6: All Six RV32I Branch Types (Taken & Not-Taken) with Poison Instructions
# Verifies BEQ, BNE, BLT, BGE, BLTU, BGEU, forwarding into branch_cmp,
# backward branch flushing, and zero state mutation from wrong-path instructions.
# Venus-compatible (.text only, base address 0x00000000).
.text
    lui  x30, 0xDEAD0       # x30 = 0xDEAD0000 poison sentinel
    addi x29, x0, 0         # x29 = poison register accumulator (must stay 0)
    addi x28, x0, 0         # x28 = pass bitmask (expected 0x00000FFF)

    addi x2, x0, 5          # x2 = 5
    addi x1, x0, 5          # x1 = 5 (immediately forwarded to BEQ!)

    # 1. BEQ taken (5 == 5)
    beq  x1, x2, beq_t_ok
    addi x29, x29, 1        # POISON (must be flushed)
    sw   x30, 64(x0)        # POISON (dmem[0x40] must stay 0)
beq_t_ok:
    ori  x28, x28, 1        # bit 0

    # 2. BEQ not-taken (5 == 6 -> false)
    addi x3, x0, 6          # x3 = 6 (immediately forwarded to BEQ!)
    beq  x1, x3, fail_trap
    ori  x28, x28, 2        # bit 1

    # 3. BNE taken (5 != 6)
    bne  x1, x3, bne_t_ok
    addi x29, x29, 2        # POISON
    sw   x30, 68(x0)        # POISON (dmem[0x44] must stay 0)
bne_t_ok:
    ori  x28, x28, 4        # bit 2

    # 4. BNE not-taken (5 != 5 -> false)
    bne  x1, x2, fail_trap
    ori  x28, x28, 8        # bit 3

    # 5. BLT taken (signed: -1 < 5 -> true; forwarded x4)
    addi x4, x0, -1         # x4 = 0xFFFFFFFF (-1 signed)
    blt  x4, x1, blt_t_ok
    addi x29, x29, 4        # POISON
    sw   x30, 72(x0)        # POISON (dmem[0x48] must stay 0)
blt_t_ok:
    ori  x28, x28, 16       # bit 4

    # 6. BLT not-taken (signed: 5 < -1 false; -1 < -1 false)
    blt  x1, x4, fail_trap
    blt  x4, x4, fail_trap
    ori  x28, x28, 32       # bit 5

    # 7. BGE taken (signed: 5 >= -1 true; -1 >= -1 true)
    bge  x1, x4, bge_t1_ok
    addi x29, x29, 8        # POISON
    sw   x30, 76(x0)        # POISON (dmem[0x4C] must stay 0)
bge_t1_ok:
    bge  x4, x4, bge_t2_ok
    addi x29, x29, 16       # POISON
    sw   x30, 80(x0)        # POISON (dmem[0x50] must stay 0)
bge_t2_ok:
    ori  x28, x28, 64       # bit 6

    # 8. BGE not-taken (signed: -1 >= 5 false)
    bge  x4, x1, fail_trap
    ori  x28, x28, 128      # bit 7

    # 9. BLTU taken (unsigned: 5 < 0xFFFFFFFF -> true)
    bltu x1, x4, bltu_t_ok
    addi x29, x29, 32       # POISON
    sw   x30, 84(x0)        # POISON (dmem[0x54] must stay 0)
bltu_t_ok:
    ori  x28, x28, 256      # bit 8

    # 10. BLTU not-taken (unsigned: 0xFFFFFFFF < 5 false; equal false)
    bltu x4, x1, fail_trap
    bltu x4, x4, fail_trap
    ori  x28, x28, 512      # bit 9

    # 11. BGEU taken (unsigned: 0xFFFFFFFF >= 5 true; equal true)
    bgeu x4, x1, bgeu_t1_ok
    addi x29, x29, 64       # POISON
    sw   x30, 88(x0)        # POISON (dmem[0x58] must stay 0)
bgeu_t1_ok:
    bgeu x1, x1, bgeu_t2_ok
    addi x29, x29, 128      # POISON
    sw   x30, 92(x0)        # POISON (dmem[0x5C] must stay 0)
bgeu_t2_ok:
    ori  x28, x28, 1024     # bit 10

    # 12. BGEU not-taken (unsigned: 5 >= 0xFFFFFFFF -> false)
    bgeu x1, x4, fail_trap
    addi x5, x0, 1
    slli x5, x5, 11
    or   x28, x28, x5       # bit 11 (x28 == 0x00000FFF)

    # 13. Backward taken branch with poison shadow (also tests BTFN / BHT)
    j    bwd_helper
bwd_target:
    addi x6, x0, 0          # counter = 0
    addi x7, x0, 4          # limit = 4
    addi x8, x0, 0          # sum = 0
bwd_loop:
    addi x6, x6, 1          # counter++ (1..4)
    add  x8, x8, x6         # sum += counter (1+2+3+4 = 10)
    blt  x6, x7, bwd_loop
    j    finish

bwd_helper:
    beq  x1, x2, bwd_target # taken backward branch
    addi x29, x29, 256      # POISON
    sw   x30, 96(x0)        # POISON (dmem[0x60] must stay 0)

fail_trap:
    ori  x29, x29, 0x7FF    # marks unexpected branch fall-through/take
    sw   x30, 100(x0)       # POISON (dmem[0x64] must stay 0)

finish:
    sw   x28, 0(x0)         # dmem[0x00] = 0x00000FFF
    sw   x29, 4(x0)         # dmem[0x04] = 0x00000000
    sw   x8,  8(x0)         # dmem[0x08] = 0x0000000A (10)

    # Halt
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
