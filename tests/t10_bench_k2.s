# T10 Kernel 2: 10x10 Nested Loop with Dependent Load-Use Hazards (Spec Section 6.3)
# Initializes arr_a[0..9] = {1..10} at 0x40 and arr_b[0..9] = {10,20..100} at 0x80,
# then computes sum_{i=0..9} sum_{j=0..9} (arr_a[i] + arr_b[j]) = 6050 (0x17A2)
# with immediate load-use dependencies in both outer (10 stalls) and inner (100 stalls)
# loops, exercising biased nested backward branches and all hazard counters.
# Venus-compatible (.text only, base address 0x00000000).
.text
    # Phase 1: Initialize arr_a[0..9] (0x40..0x64) and arr_b[0..9] (0x80..0xA4)
    addi x5,  x0, 0         # k = 0
    addi x6,  x0, 10        # N = 10
    addi x8,  x0, 64        # ptr_a = 0x40
    addi x9,  x0, 128       # ptr_b = 0x80
    addi x10, x0, 1         # val_a = 1
    addi x11, x0, 10        # val_b = 10
init_loop:
    sw   x10, 0(x8)         # arr_a[k] = k + 1
    sw   x11, 0(x9)         # arr_b[k] = (k + 1) * 10
    addi x8,  x8, 4
    addi x9,  x9, 4
    addi x10, x10, 1
    addi x11, x11, 10
    addi x5,  x5, 1
    blt  x5,  x6, init_loop # 9 T, 1 NT

    # Phase 2: 10x10 Nested Loop with dependent load-use sequences
    addi x5,  x0, 0         # i = 0
    addi x8,  x0, 64        # ptr_a = 0x40
    addi x12, x0, 0         # acc = 0
    addi x13, x0, 0         # inner_iters = 0

outer_loop:
    lw   x14, 0(x8)         # load arr_a[i]
    add  x15, x14, x0       # LOAD-USE HAZARD (10 stalls): x15 = arr_a[i]
    addi x7,  x0, 0         # j = 0
    addi x9,  x0, 128       # ptr_b = 0x80

inner_loop:
    lw   x16, 0(x9)         # load arr_b[j]
    add  x17, x15, x16      # LOAD-USE HAZARD (100 stalls): x17 = arr_a[i] + arr_b[j]
    add  x12, x12, x17      # acc += x17
    addi x13, x13, 1        # inner_iters++
    addi x9,  x9, 4
    addi x7,  x7, 1
    blt  x7,  x6, inner_loop # inner backward branch (90 T, 10 NT)

    addi x8,  x8, 4
    addi x5,  x5, 1
    blt  x5,  x6, outer_loop # outer backward branch (9 T, 1 NT)

    # Store benchmark results
    sw   x12, 0(x0)         # dmem[0x00] = 6050 (0x000017A2)
    sw   x5,  4(x0)         # dmem[0x04] = 10   (0x0000000A)
    sw   x13, 8(x0)         # dmem[0x08] = 100  (0x00000064)

    # Simulation halt convention
    addi x31, x0, 1
    sw   x31, 0x7FC(x0)
    nop
done:
    j    done
    nop
    nop
