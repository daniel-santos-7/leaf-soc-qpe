.include "test.inc"

.section .text
.globl _start

_start:
    qpe.ftw   8
    qpe.pow   9
    qpe.amp   1
    qpe.drag  18
    qpe.env   19
    qpe.delay 20

    li   t2, 0x0F1E2D3C
    csrw mscratch, t2
    la   t1, values
    li   s0, 0x12345678
    lw   s1, 0(t1)
    lhu  s2, 4(t1)
    lb   s4, 6(t1)
    csrr s3, mscratch
    j    2f

.org 0xFC
2:  jal  ra, 3f
3:  qpe.trigger
    qpe.wait
    finish

.section .rodata
.balign 4
values:
    .word 0x9ABCDEF0
    .half 0x8421
    .byte 0xA5
    .balign 4
