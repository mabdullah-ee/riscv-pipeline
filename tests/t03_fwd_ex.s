# T3: RAW Forwarding from EX/MEM (rs1, rs2, both, double-match priority, store-data, x0 suppression)
# Pass criterion: Correct stored results with 0 load-use stall cycles.
# Venus-compatible (.text only, base address 0x00000000).
.text
    # Base values
    addi x1, x0, 10         # x1 = 10
    addi x2, x0, 20         # x2 = 20

    # Back-to-back EX/MEM forward on rs1 (x2) and MEM/WB forward on rs2 (x1)
    add  x3, x2, x1         # x3 = 20 + 10 = 30 (0x1E)

    # Back-to-back EX/MEM forward on rs2 (x3)
    sub  x4, x1, x3         # x4 = 10 - 30 = -20 (0xFFFFFFEC)

    # Back-to-back EX/MEM forward on both rs1 and rs2 (x4)
    add  x5, x4, x4         # x5 = -40 (0xFFFFFFD8)

    # Double-match priority: EX/MEM (newest=7) must override MEM/WB (older=100)
    addi x6, x0, 100        # older write to x6
    addi x6, x0, 7          # newer write to x6
    add  x7, x6, x6         # x7 = 14 (0x0E), NOT 200

    # Store-data forwarding (b_fwd path immediately from EX/MEM)
    addi x8, x0, 99         # x8 = 99 (0x63)
    sw   x8, 0(x0)          # dmem[0x00] = 0x00000063

    # Store-address forwarding (a_fwd path immediately from EX/MEM)
    addi x9, x0, 4          # x9 = 4
    sw   x3, 0(x9)          # dmem[0x04] = 0x0000001E

    # Store earlier results
    sw   x4, 8(x0)          # dmem[0x08] = 0xFFFFFFEC
    sw   x5, 12(x0)         # dmem[0x0C] = 0xFFFFFFD8
    sw   x7, 16(x0)         # dmem[0x10] = 0x0000000E

    # x0 immutability & forward-to-x0 suppression
    addi x0, x0, 123        # must be ignored
    add  x10, x0, x0        # must read 0, NOT forward 123
    sw   x10, 20(x0)        # dmem[0x14] = 0x00000000

    # Chained EX/MEM forwarding across shift & bitwise ops
    addi x11, x0, 3         # x11 = 3
    sll  x12, x1, x11       # x12 = 10 << 3 = 80 (0x50)
    xor  x13, x12, x1       # x13 = 80 ^ 10 = 90 (0x5A)
    sw   x13, 24(x0)        # dmem[0x18] = 0x0000005A

    # Simulation halt convention: write 1 to 0x7FC and loop
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
