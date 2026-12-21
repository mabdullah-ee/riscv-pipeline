# T5: Load-Use Hazards (lw -> ALU rs1/rs2/both, lw -> sw data/addr, lw -> branch, lw -> jalr)
# Pass criterion: All loaded values forward cleanly after exactly 1 stall cycle per hazard.
# Venus-compatible (.text only, base address 0x00000000).
.text
    lui  x30, 0xDEAD0        # poison sentinel
    addi x29, x0, 0          # poison accumulator (must remain 0)

    # Seed DMEM test values at 0x40..0x54
    addi x1, x0, 100         # 0x64
    addi x2, x0, 25          # 0x19
    addi x3, x0, 0x100       # target store address 0x100
    auipc x4, 0              # base PC for computing jalr target below
    sw   x1, 0x40(x0)        # dmem[0x40] = 100
    sw   x2, 0x44(x0)        # dmem[0x44] = 25
    sw   x3, 0x48(x0)        # dmem[0x48] = 0x100

    # 1. Load-use -> ALU rs1 (1 stall)
    lw   x5, 0x40(x0)
    add  x6, x5, x2          # STALL #1: x6 = 100 + 25 = 125 (0x7D)
    sw   x6, 0(x0)           # dmem[0x00] = 0x0000007D

    # 2. Load-use -> ALU rs2 (1 stall)
    lw   x7, 0x44(x0)
    sub  x8, x1, x7          # STALL #2: x8 = 100 - 25 = 75 (0x4B)
    sw   x8, 4(x0)           # dmem[0x04] = 0x0000004B

    # 3. Load-use -> ALU both rs1 and rs2 (1 stall)
    lw   x9, 0x44(x0)
    add  x10, x9, x9         # STALL #3: x10 = 25 + 25 = 50 (0x32)
    sw   x10, 8(x0)          # dmem[0x08] = 0x00000032

    # 4. Load-use -> SW store-data (b_fwd after 1 stall)
    lw   x11, 0x40(x0)
    sw   x11, 12(x0)         # STALL #4: dmem[0x0C] = 100 (0x64)

    # 5. Load-use -> SW store-address (a_fwd after 1 stall)
    lw   x12, 0x48(x0)
    sw   x6,  0(x12)         # STALL #5: dmem[0x100] = 125 (0x7D)

    # 6. Load-use -> Branch TAKEN with poison shadow (1 stall + redirect)
    lw   x13, 0x40(x0)
    beq  x13, x1, lu_br_ok   # STALL #6: 100 == 100 -> taken!
    addi x29, x29, 1         # POISON
    sw   x30, 0x60(x0)       # POISON (dmem[0x60] must remain 0)
lu_br_ok:
    addi x14, x0, 1          # marker = 1

    # 7. Load-use -> Branch NOT-TAKEN (1 stall)
    lw   x15, 0x44(x0)
    beq  x15, x1, lu_fail    # STALL #7: 25 == 100 -> not taken
    addi x14, x14, 2         # marker = 3

    # 8. Load-use -> JALR with poison shadow (1 stall + redirect)
    auipc x16, 0             # x16 = PC of this auipc
    addi  x16, x16, 28       # target = lu_jalr_ok (+7 words = +28 bytes)
    sw    x16, 0x4C(x0)      # save jump target in DMEM
    lw    x17, 0x4C(x0)      # load jump target
    jalr  x18, 0(x17)        # STALL #8: jump to lu_jalr_ok, link in x18
    addi  x29, x29, 2        # POISON
    sw    x30, 0x64(x0)      # POISON (dmem[0x64] must remain 0)
lu_jalr_ok:
    addi x14, x14, 4         # marker = 7
    sw   x14, 16(x0)         # dmem[0x10] = 7
    sw   x29, 20(x0)         # dmem[0x14] = 0 (zero poison)
    j    lu_done

lu_fail:
    addi x29, x29, 99
    sw   x29, 20(x0)

lu_done:
    # Simulation halt convention
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
