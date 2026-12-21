# T1: All RV32I R-type and I-type ALU Operations, LUI, AUIPC, and x0 Immutability
# NOP-padded (3 NOPs between dependent instructions) for Sync 1 baseline datapath.
# Venus-compatible (.text only, base address 0x00000000).
.text
    # Seed base operands (independent registers, followed by 3 NOPs before first use)
    addi x1, x0, 15          # x1 = 15 (0x0000000F)
    addi x2, x0, -16         # x2 = -16 (0xFFFFFFF0)
    addi x3, x0, 4           # x3 = 4 (shift amount)
    addi x4, x0, 36          # x4 = 36 (shift amount mask test: 36 & 31 = 4)
    nop
    nop
    nop

    # --- I-type ALU operations (ADDI, ANDI, ORI, XORI, SLLI, SRLI, SRAI, SLTI, SLTIU) ---
    addi  x5,  x1, -20       # x5  = 15 + (-20) = -5 (0xFFFFFFFB)
    andi  x6,  x1, 0x0A      # x6  = 0x0F & 0x0A = 0x0000000A
    ori   x7,  x1, 0xF0      # x7  = 0x0F | 0xF0 = 0x000000FF
    xori  x8,  x1, 0x55      # x8  = 0x0F ^ 0x55 = 0x0000005A
    slli  x9,  x1, 4         # x9  = 0x0F << 4   = 0x000000F0
    srli  x10, x2, 4         # x10 = 0xFFFFFFF0 >> 4 (logical)    = 0x0FFFFFFF
    srai  x11, x2, 4         # x11 = 0xFFFFFFF0 >>> 4 (arith)     = 0xFFFFFFFF
    slti  x12, x2, 10        # x12 = (-16 < 10) signed            = 1
    slti  x13, x1, -1        # x13 = (15 < -1) signed             = 0
    sltiu x14, x1, -1        # x14 = (15 < 0xFFFFFFFF) unsigned   = 1
    sltiu x15, x2, 10        # x15 = (0xFFFFFFF0 < 10) unsigned   = 0
    nop
    nop
    nop

    # Store I-type ALU results to dmem[0x00..0x28]
    sw x5,  0(x0)            # dmem[0x00] = 0xFFFFFFFB
    sw x6,  4(x0)            # dmem[0x04] = 0x0000000A
    sw x7,  8(x0)            # dmem[0x08] = 0x000000FF
    sw x8,  12(x0)           # dmem[0x0C] = 0x0000005A
    sw x9,  16(x0)           # dmem[0x10] = 0x000000F0
    sw x10, 20(x0)           # dmem[0x14] = 0x0FFFFFFF
    sw x11, 24(x0)           # dmem[0x18] = 0xFFFFFFFF
    sw x12, 28(x0)           # dmem[0x1C] = 0x00000001
    sw x13, 32(x0)           # dmem[0x20] = 0x00000000
    sw x14, 36(x0)           # dmem[0x24] = 0x00000001
    sw x15, 40(x0)           # dmem[0x28] = 0x00000000

    # --- R-type ALU operations (ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU) ---
    add  x16, x1,  x2        # x16 = 15 + (-16) = -1 (0xFFFFFFFF)
    sub  x17, x1,  x2        # x17 = 15 - (-16) = 31 (0x0000001F)
    and  x18, x7,  x8        # x18 = 0xFF & 0x5A = 0x0000005A
    or   x19, x6,  x9        # x19 = 0x0A | 0xF0 = 0x000000FA
    xor  x20, x7,  x8        # x20 = 0xFF ^ 0x5A = 0x000000A5
    sll  x21, x1,  x4        # x21 = 0x0F << (36 & 31 = 4) = 0x000000F0
    srl  x22, x2,  x3        # x22 = 0xFFFFFFF0 >> 4       = 0x0FFFFFFF
    sra  x23, x2,  x4        # x23 = 0xFFFFFFF0 >>> (36&31)= 0xFFFFFFFF
    slt  x24, x2,  x1        # x24 = (-16 < 15) signed     = 1
    sltu x25, x2,  x1        # x25 = (0xFFFFFFF0 < 15) u   = 0
    sltu x26, x1,  x2        # x26 = (15 < 0xFFFFFFF0) u   = 1
    nop
    nop
    nop

    # Store R-type ALU results to dmem[0x2C..0x54]
    sw x16, 44(x0)           # dmem[0x2C] = 0xFFFFFFFF
    sw x17, 48(x0)           # dmem[0x30] = 0x0000001F
    sw x18, 52(x0)           # dmem[0x34] = 0x0000005A
    sw x19, 56(x0)           # dmem[0x38] = 0x000000FA
    sw x20, 60(x0)           # dmem[0x3C] = 0x000000A5
    sw x21, 64(x0)           # dmem[0x40] = 0x000000F0
    sw x22, 68(x0)           # dmem[0x44] = 0x0FFFFFFF
    sw x23, 72(x0)           # dmem[0x48] = 0xFFFFFFFF
    sw x24, 76(x0)           # dmem[0x4C] = 0x00000001
    sw x25, 80(x0)           # dmem[0x50] = 0x00000000
    sw x26, 84(x0)           # dmem[0x54] = 0x00000001

    # --- Upper Immediates (LUI, AUIPC) & x0 immutability ---
    lui   x27, 0x12345       # x27 = 0x12345000
    auipc x28, 0x00001       # x28 = PC_auipc + 0x00001000
    addi  x0,  x0, 123       # x0 must remain 0
    nop
    nop
    nop
    add   x29, x0, x0        # x29 = 0x00000000
    nop
    nop
    nop
    sw x27, 88(x0)           # dmem[0x58] = 0x12345000
    sw x28, 92(x0)           # dmem[0x5C] = PC_auipc + 0x00001000
    sw x29, 96(x0)           # dmem[0x60] = 0x00000000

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
