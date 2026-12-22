.include "defs.inc"
.include "qpe.inc"

.macro finish
    li t0, HALT_CMD_ADDR
    li t1, HALT_CMD_DATA
    sw t1, 0(t0)
9:  j 9b
.endm
