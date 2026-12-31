APP_EXE  = uart-io
APP_SRC  = main.c ../common/leaf.h ../common/leaf.c $(STARTUP)
RISCV_GCC_OPTS = -nostartfiles -T $(LDSCRIPT) -march=$(MARCH) -mabi=$(MABI) -O2
include ../common/common.mk