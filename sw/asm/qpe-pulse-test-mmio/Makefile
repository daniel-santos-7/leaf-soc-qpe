COMMON_DIR = ../common
APP_EXE  = qpe-pulse-test-mmio
APP_SRC  = start.S

RISCV_GCC_OPTS = -nostartfiles -nostdlib -Ttext 0x90000000 -march=$(MARCH) -mabi=$(MABI) -O0

include $(COMMON_DIR)/common.mk
