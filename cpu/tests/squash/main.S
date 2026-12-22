.include "test.inc"

.section .text
.globl _start

_start:
    la   t1, trap_handler
    csrw mtvec, t1
    la   t1, values
    li   t5, 0
    qpe.ftw 8
    qpe.pow 9
    qpe.env 19
    li   s0, 0xAAAA0001
    li   s1, 0xBBBB0002

    beq  x0, x0, 1f
    li   s0, -1
    qpe.trigger
1:  ecall
    lw   s1, 1(t1)
    mv   s3, t5
    lw   s1, 1(t1)
    qpe.trigger
    qpe.wait
    mv   s3, t5
    qpe.trigger
    qpe.wait
    finish

.balign 4
trap_handler:
    addi t5, t5, 1
    csrr t6, mepc
    addi t6, t6, 4
    csrw mepc, t6
    mret

.section .rodata
.balign 4
values:
    .word 0xDEADDEAD
    .word 0xDEADDEAD
