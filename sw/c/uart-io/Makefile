COMMON_DIR = ../common
APP_EXE  = uart-io
APP_SRC  = main.c $(COMMON_DIR)/leaf.h $(COMMON_DIR)/leaf.c $(STARTUP)
RISCV_GCC_OPTS = -nostartfiles -T $(LDSCRIPT) -march=$(MARCH) -mabi=$(MABI) -O2
include $(COMMON_DIR)/common.mk