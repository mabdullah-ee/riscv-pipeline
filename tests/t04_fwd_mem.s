# T4: MEM/WB Forwarding, Double-Match Priority (EX/MEM > MEM/WB), LUI/AUIPC & Store Forwarding
# Pass criterion: Consumer receives newest value (EX/MEM priority) with 0 load-use stalls.
# Venus-compatible (.text only, base address 0x00000000).
.text
    # 1. MEM/WB forward on rs1 (1 intervening independent instruction)
    addi x1, x0, 40          # producer (MEM/WB when x3 is in EX)
    addi x2, x0, 5           # intervening independent instruction
    add  x3, x1, x2          # rs1=x1 from MEM/WB (40), rs2=x2 from EX/MEM (5) -> x3 = 45 (0x2D)

    # 2. MEM/WB forward on rs2 (1 intervening independent instruction)
    addi x4, x0, 12          # producer -> MEM/WB
    addi x5, x0, 100         # independent
    sub  x6, x5, x4          # rs1=x5 from EX/MEM (100), rs2=x4 from MEM/WB (12) -> x6 = 88 (0x58)

    # 3. MEM/WB forward on BOTH rs1 and rs2
    addi x7, x0, 19          # producer -> MEM/WB
    addi x8, x0, 3           # independent
    add  x9, x7, x7          # both from MEM/WB -> x9 = 38 (0x26)

    # 4. Double-match priority on rs1 (EX/MEM must beat MEM/WB)
    addi x10, x0, 500        # older write to x10 (MEM/WB)
    addi x10, x0, 11         # newer write to x10 (EX/MEM)
    add  x11, x10, x8        # must use 11 + 3 = 14 (0x0E), NOT 503

    # 5. Double-match priority on rs2 (EX/MEM must beat MEM/WB)
    addi x12, x0, 700        # older write to x12 (MEM/WB)
    addi x12, x0, 6          # newer write to x12 (EX/MEM)
    sub  x13, x11, x12       # must use 14 - 6 = 8 (0x08), NOT 14 - 700

    # 6. Double-match priority on BOTH rs1 and rs2
    addi x14, x0, 999        # older write to x14 (MEM/WB)
    addi x14, x0, 25         # newer write to x14 (EX/MEM)
    add  x15, x14, x14       # must use 25 + 25 = 50 (0x32), NOT 1998

    # 7. LUI and AUIPC forwarding (both EX/MEM and MEM/WB)
    lui   x16, 0x12345       # x16 = 0x12345000
    ori   x16, x16, 0x678    # EX/MEM fwd of LUI -> x16 = 0x12345678
    auipc x17, 0x00001       # x17 = PC_auipc + 0x1000
    addi  x18, x0, 16        # independent (pushes x17 to MEM/WB)
    add   x19, x17, x18      # MEM/WB fwd of AUIPC + EX/MEM fwd of x18

    # 8. Store-data and store-address forwarding from MEM/WB
    addi x20, x0, 0x77       # store data -> MEM/WB
    addi x21, x0, 32         # store base addr -> EX/MEM
    sw   x20, 0(x21)         # dmem[0x20] = 0x00000077 (addr EX/MEM, data MEM/WB)

    addi x22, x0, 36         # store base addr -> MEM/WB
    addi x23, x0, 0x55       # store data -> EX/MEM
    sw   x23, 0(x22)         # dmem[0x24] = 0x00000055 (addr MEM/WB, data EX/MEM)

    # Store all computed results to dmem[0x00..0x1C]
    sw x3,  0(x0)            # dmem[0x00] = 0x0000002D
    sw x6,  4(x0)            # dmem[0x04] = 0x00000058
    sw x9,  8(x0)            # dmem[0x08] = 0x00000026
    sw x11, 12(x0)           # dmem[0x0C] = 0x0000000E
    sw x13, 16(x0)           # dmem[0x10] = 0x00000008
    sw x15, 20(x0)           # dmem[0x14] = 0x00000032
    sw x16, 24(x0)           # dmem[0x18] = 0x12345678
    sw x19, 28(x0)           # dmem[0x1C] = PC_auipc + 0x1010

    # Simulation halt convention
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
