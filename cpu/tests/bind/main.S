.include "test.inc"

.section .text
.globl _start

_start:
    li s0, 0x11111111
    qpe.trigger
    qpe.wait

    qpe.ftw 8
    qpe.pow 8
    qpe.trigger
    qpe.wait

    li s0, 0x22222222
    qpe.trigger
    qpe.wait

    qpe.ftw 0
    li s0, 0x33333333
    addi x0, x0, 5
    qpe.trigger
    qpe.wait

    qpe.env 19
    nop
    nop
    csrr s3, QPE_CSR_ENV
    qpe.trigger
    qpe.wait
    finish
