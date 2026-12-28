APP_EXE  = qpe-test
APP_SRC  = start.S ../common/uart.S

RISCV_GCC_OPTS = -nostartfiles -nostdlib -Ttext 0x90000000 -march=$(MARCH) -mabi=$(MABI) -O0

include ../common/common.mk
