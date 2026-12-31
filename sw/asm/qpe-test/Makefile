COMMON_DIR = ../common
APP_EXE  = qpe-test
APP_SRC  = start.S $(COMMON_DIR)/uart.S

RISCV_GCC_OPTS = -nostartfiles -nostdlib -Ttext 0x90000000 -march=$(MARCH) -mabi=$(MABI) -O0

include $(COMMON_DIR)/common.mk
