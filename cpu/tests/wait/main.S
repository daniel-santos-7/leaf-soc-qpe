.include "test.inc"

.section .text
.globl _start

_start:
    qpe.ftw 8
    qpe.pow 9
    qpe.env 19

    li   s0, 1
    csrr a0, cycle
    qpe.trigger
    qpe.wait
    csrr a1, cycle
    csrr t1, QPE_CSR_TRIG
    sub  t2, a1, a0
    sltiu s1, t2, 200
    xori s1, s1, 1
    addi s3, t1, 0x100
    li   s0, 2
    qpe.trigger
    qpe.wait

    li   s1, 0
    li   s3, 0
    li   s0, 3
    qpe.trigger
    li   s0, 4
    qpe.trigger
    csrr a0, cycle
    qpe.wait
    csrr a1, cycle
    csrr t1, QPE_CSR_TRIG
    sub  t2, a1, a0
    sltiu s1, t2, 390
    xori s1, s1, 1
    addi s3, t1, 0x100
    li   s0, 5
    qpe.trigger
    qpe.wait

    li   s1, 0
    li   s3, 0
    li   s0, 6
    qpe.trigger
    csrr a0, cycle
    beq  x0, x0, 1f
    qpe.wait
1:  csrr a1, cycle
    sub  t2, a1, a0
    sltiu s1, t2, 50
    qpe.wait
    li   s0, 7
    qpe.trigger
    qpe.wait
    finish
