# T7: JAL and JALR Link Register, Forwarding, LSB Clearing, Nested Calls & Poison Flush
# Verifies:
#   1) Immediate EX/MEM forwarding of JAL link value (mem_fwd_data = mem_pc_plus4)
#   2) JAL poison shadow squashing & JAL x0 link suppression
#   3) Nested call/return flow (main -> fn_outer -> fn_inner -> fn_outer -> main)
#      including load-use stall before JALR return
#   4) JALR base-register EX/MEM forwarding, odd-address LSB masking (& ~1), rd==rs1
# Venus-compatible (.text only, base address 0x00000000).
.text
    addi x2,  x0, 256       # sp = 0x100
    lui  x30, 0xDEAD0       # x30 = 0xDEAD0000 poison sentinel
    addi x29, x0, 0         # x29 = poison accumulator (must stay 0)

    # 1. Immediate consumption of JAL link value (PC+4 == target -> no flush,
    #    tests EX/MEM forwarding of mem_pc_plus4 directly into next instruction!)
    jal  x5, jal_next       # PC = 0x0C -> x5 = 0x10
jal_next:
    addi x6, x5, 4          # Immediately reads x5 from EX/MEM! x6 = 0x14
    sw   x5, 0(x0)          # dmem[0x00] = 0x00000010
    sw   x6, 4(x0)          # dmem[0x04] = 0x00000014

    # 2. JAL x0 with poison shadow (x0 must remain 0; poison must be flushed)
    jal  x0, after_jal_x0
    addi x29, x29, 1        # POISON
    sw   x30, 64(x0)        # POISON (dmem[0x40] must stay 0)
after_jal_x0:
    add  x7, x0, x0         # x7 = 0
    sw   x7, 8(x0)          # dmem[0x08] = 0x00000000

    # 3. Nested subroutine call: main -> fn_outer -> fn_inner
    addi x10, x0, 5         # a0 = 5
    jal  x1, fn_outer       # ra = PC_call + 4; fn_outer adds 10, calls fn_inner (+32)
    addi x10, x10, 100      # a0 = 5 + 10 + 32 + 100 = 147 (0x93)
    sw   x10, 12(x0)        # dmem[0x0C] = 0x00000093
    sw   x1,  16(x0)        # dmem[0x10] = saved return address of fn_outer call

    # 4. JALR with EX/MEM base forwarding, LSB clearing (odd target), rd == rs1, poison shadow
    auipc x11, 0            # x11 = PC of this auipc (0x44)
    addi  x11, x11, 21      # target = jalr_target (0x44 + 20 = 0x58) + 1 (odd LSB must be cleared!)
    jalr  x11, 0(x11)       # jumps to (x11 + 0) & ~1 == jalr_target; writes link PC+4 (0x50) into x11
    addi  x29, x29, 8       # POISON
    sw    x30, 76(x0)       # POISON (dmem[0x4C] must stay 0)
jalr_target:
    sw   x11, 20(x0)        # dmem[0x14] = link address (PC_jalr + 4)
    sw   x29, 24(x0)        # dmem[0x18] = 0x00000000 (no poison executed)

    # Halt
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop

# -----------------------------------------------------------------------------
# Subroutines
# -----------------------------------------------------------------------------
fn_outer:
    addi x2, x2, -4         # allocate stack slot
    sw   x1, 0(x2)          # save caller ra
    addi x10, x10, 10       # a0 += 10
    jal  x1, fn_inner       # nested call
    lw   x1, 0(x2)          # restore caller ra (immediately used by jalr -> load-use!)
    jalr x0, 0(x1)          # return to main (after 1-cycle load-use stall + WB fwd)
    addi x29, x29, 2        # POISON
    sw   x30, 68(x0)        # POISON (dmem[0x44] must stay 0)

fn_inner:
    addi x10, x10, 32       # a0 += 32
    jalr x0, 0(x1)          # return to fn_outer
    addi x29, x29, 4        # POISON
    sw   x30, 72(x0)        # POISON (dmem[0x48] must stay 0)
