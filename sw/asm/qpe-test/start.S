.include "../common/qpe.inc"

.equ PULSE_ENV, 0x01000000

.macro pulse
    csrr t3, cycle
    qpe.trigger
    qpe.wait
    csrr t4, cycle
    sub  a0, t4, t3
.endm

.macro check n, delay
    li   a7, \n
    sub  t5, a0, s11
    li   t6, \delay
    sub  t5, t5, t6
    addi t5, t5, 2
    sltiu t5, t5, 5
    beqz t5, fail
.endm

.section .text
.globl _start

_start:
    la   t0, trap_handler
    csrw mtvec, t0
    li   s3, 0

    qpe.env 26
    li   s10, PULSE_ENV
    pulse
    mv   s11, a0
    li   a7, 0
    sltiu t5, s11, 256
    bnez t5, fail

    qpe.delay 9
    li   s1, 0x123
    pulse
    check 1, 0x123

    la   t1, values
    lw   s1, 0(t1)
    pulse
    check 2, 0x1F0

    li   t1, 0x2A0
    csrw mscratch, t1
    csrr s1, mscratch
    pulse
    check 3, 0x2A0

    qpe.delay 1
    j    2f
.org 0x3FC
2:  jal  ra, 3f
3:  pulse
    check 4, 0x400

    li   s2, 0x300
    qpe.delay 18
    pulse
    check 5, 0x400

    li   s2, 0x180
    pulse
    check 6, 0x180

    qpe.delay 0
    li   s2, 0x700
    addi x0, x0, 0x55
    pulse
    check 7, 0x180

    li   a7, 8
    qpe.delay 18
    nop
    nop
    csrr t1, QPE_CSR_DELAY
    li   t2, 18
    bne  t1, t2, fail

    li   s2, 0x0C0
    beq  x0, x0, 4f
    li   s2, 0x7FF
4:  la   t1, values
    lw   s2, 1(t1)
    pulse
    check 9, 0x0C0
    li   a7, 10
    li   t2, 1
    bne  s3, t2, fail

    li   s2, 0
    csrr t3, cycle
    qpe.trigger
    qpe.trigger
    li   s2, 0
    qpe.wait
    csrr t4, cycle
    sub  s11, t4, t3

    li   s2, 0x100
    csrr t3, cycle
    qpe.trigger
    qpe.trigger
    li   s2, 0x300
    qpe.wait
    csrr t4, cycle
    sub  a0, t4, t3
    check 11, 0x400

    li   a7, 12
    csrr t1, QPE_CSR_TRIG
    andi t1, t1, 2
    beqz t1, fail

    li   a7, 13
    qpe.trigger
    csrr t3, cycle
    beq  x0, x0, 5f
    qpe.wait
5:  csrr t4, cycle
    qpe.wait
    sub  a0, t4, t3
    sltiu t5, a0, 50
    beqz t5, fail

    la   s4, msg_ok
    j    print

fail:
    la   s4, msg_fail
    call puts
    addi a0, a7, '0'
    sltiu t1, a7, 10
    bnez t1, 9f
    addi a0, a7, 'A' - 10
9:  call uart_write
    la   s4, msg_nl

print:
    call puts
6:  wfi
    j    6b

puts:
    mv   s5, ra
7:  lbu  a0, 0(s4)
    beqz a0, 8f
    call uart_write
    addi s4, s4, 1
    j    7b
8:  mv   ra, s5
    ret

.balign 4
trap_handler:
    addi s3, s3, 1
    csrr t6, mepc
    addi t6, t6, 4
    csrw mepc, t6
    mret

.section .rodata
.balign 4
values:
    .word 0x000001F0
    .word 0
msg_ok:
    .asciz "QPE ok\n"
msg_fail:
    .asciz "QPE fail "
msg_nl:
    .asciz "\n"
