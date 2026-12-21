# T2: Load/Store (lw/sw) with Positive & Negative Offsets and Store-Then-Load
# NOP-padded (3 NOPs between dependent instructions) for Sync 1 baseline datapath.
# Venus-compatible (.text only, base address 0x00000000).
.text
    # Construct full 32-bit test patterns and base address pointers
    lui  x1, 0xDEAD0         # x1 = 0xDEAD0000
    lui  x2, 0xCAFE0         # x2 = 0xCAFE0000
    lui  x3, 0x12345         # x3 = 0x12345000
    lui  x4, 0x80000         # x4 = 0x80000000
    addi x10, x0, 64         # x10 = base pointer 0x00000040
    addi x11, x0, 128        # x11 = base pointer 0x00000080
    nop
    nop
    nop

    ori  x1, x1, 0x7EE       # x1 = 0xDEAD07EE
    ori  x2, x2, 0x5AB       # x2 = 0xCAFE05AB
    ori  x3, x3, 0x678       # x3 = 0x12345678
    ori  x4, x4, 0x001       # x4 = 0x80000001
    addi x5, x0, -42         # x5 = 0xFFFFFFD6 (-42)
    nop
    nop
    nop

    # 1. Store using zero and positive offsets from x0 and x10 (0x40)
    sw x1, 0(x0)             # dmem[0x00] = 0xDEAD07EE
    sw x2, 4(x0)             # dmem[0x04] = 0xCAFE05AB
    sw x3, 0(x10)            # dmem[0x40] = 0x12345678
    sw x4, 8(x10)            # dmem[0x48] = 0x80000001
    sw x5, 16(x10)           # dmem[0x50] = 0xFFFFFFD6

    # 2. Store using negative offsets from x10 (0x40) and x11 (0x80)
    sw x1, -4(x10)           # dmem[0x3C] = 0xDEAD07EE
    sw x2, -16(x10)          # dmem[0x30] = 0xCAFE05AB
    sw x5, -60(x11)          # dmem[0x44] = 0xFFFFFFD6
    nop
    nop
    nop

    # 3. Store-then-load with positive and negative offsets
    lw x12, 0(x0)            # x12 = dmem[0x00] = 0xDEAD07EE
    lw x13, 4(x0)            # x13 = dmem[0x04] = 0xCAFE05AB
    lw x14, 0(x10)           # x14 = dmem[0x40] = 0x12345678
    lw x15, 8(x10)           # x15 = dmem[0x48] = 0x80000001
    lw x16, -4(x10)          # x16 = dmem[0x3C] = 0xDEAD07EE
    lw x17, -16(x10)         # x17 = dmem[0x30] = 0xCAFE05AB
    lw x18, -60(x11)         # x18 = dmem[0x44] = 0xFFFFFFD6
    lw x19, 16(x10)          # x19 = dmem[0x50] = 0xFFFFFFD6
    nop
    nop
    nop

    # 4. Overwrite an existing location and re-load (store-then-load update)
    sw x3, 0(x0)             # overwrite dmem[0x00] = 0x12345678
    nop
    nop
    nop
    lw x20, 0(x0)            # x20 = updated dmem[0x00] = 0x12345678
    lw x0,  0(x0)            # load to x0 must be ignored
    nop
    nop
    nop

    # 5. Compute ALU op on loaded values to verify lw -> regfile -> ALU -> sw round-trip
    add x21, x14, x18        # x21 = 0x12345678 + (-42) = 0x1234564E
    xor x22, x16, x17        # x22 = 0xDEAD07EE ^ 0xCAFE05AB = 0x14530245
    add x23, x0,  x0         # x23 = 0x00000000 (verifies lw x0 ignored)
    nop
    nop
    nop

    # 6. Write back loaded/computed verification words to dmem[0x80..0xAC]
    sw x12, 0(x11)           # dmem[0x80] = 0xDEAD07EE
    sw x13, 4(x11)           # dmem[0x84] = 0xCAFE05AB
    sw x14, 8(x11)           # dmem[0x88] = 0x12345678
    sw x15, 12(x11)          # dmem[0x8C] = 0x80000001
    sw x16, 16(x11)          # dmem[0x90] = 0xDEAD07EE
    sw x17, 20(x11)          # dmem[0x94] = 0xCAFE05AB
    sw x18, 24(x11)          # dmem[0x98] = 0xFFFFFFD6
    sw x19, 28(x11)          # dmem[0x9C] = 0xFFFFFFD6
    sw x20, 32(x11)          # dmem[0xA0] = 0x12345678
    sw x21, 36(x11)          # dmem[0xA4] = 0x1234564E
    sw x22, 40(x11)          # dmem[0xA8] = 0x14530245
    sw x23, 44(x11)          # dmem[0xAC] = 0x00000000

    # Simulation halt convention: write 1 to 0x7FC and loop
    addi x31, x0, 1
    nop
    nop
    nop
    sw   x31, 0x7FC(x0)
    nop
    nop
    nop
done:
    j    done
    nop
    nop
    nop
