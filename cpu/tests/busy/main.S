.include "test.inc"

.section .text
.globl _start

_start:
    qpe.ftw 8
    qpe.env 19

    li   s0, 1
    qpe.trigger
    li   s0, 2
    qpe.trigger
    nop
    nop
    csrr t1, QPE_CSR_TRIG
    addi s3, t1, 0x100
    li   s0, 3
    qpe.trigger
    qpe.wait

    csrr t1, QPE_CSR_TRIG
    addi s3, t1, 0x100
    csrwi QPE_CSR_TRIG, 0
    li   s0, 4
    qpe.trigger
    qpe.wait
    finish
