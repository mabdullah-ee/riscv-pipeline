# T10 Kernel 1: Count-and-Sum with Alternating Branch (Spec Section 6.3)
# Iterates i = 0..99 summing even integers (expected result 2450 = 0x992 at dmem[0]).
# Combines a strongly biased backward loop-back branch (99 T / 1 NT) with an
# alternating forward branch (i & 1: 50 NT / 50 T) to evaluate BP_MODE 0, 1, and 2.
# Venus-compatible (.text only, base address 0x00000000).
.text
    addi x5, x0, 0          # i = 0
    addi x6, x0, 100        # limit = 100
    addi x7, x0, 0          # sum = 0
    addi x28, x0, 0         # even_count = 0

loop:
    andi x29, x5, 1         # x29 = i & 1 (alternates 0, 1, 0, 1, ...)
    bne  x29, x0, skip_add  # forward alternating branch (NT on even, T on odd)
    add  x7, x7, x5         # sum += i
    addi x28, x28, 1        # even_count++
skip_add:
    addi x5, x5, 1          # i++
    blt  x5, x6, loop       # backward biased loop-back branch (99 T, 1 NT)

    sw   x7,  0(x0)         # dmem[0x00] = 2450 (0x00000992)
    sw   x5,  4(x0)         # dmem[0x04] = 100  (0x00000064)
    sw   x28, 8(x0)         # dmem[0x08] = 50   (0x00000032)

    # Simulation halt convention
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
