RISCV_PREFIX  = riscv32-unknown-elf
RISCV_GCC     = $(RISCV_PREFIX)-gcc
RISCV_OBJDUMP = $(RISCV_PREFIX)-objdump
RISCV_OBJCOPY = $(RISCV_PREFIX)-objcopy

MARCH = rv32i
MABI  = ilp32

ASM_COMMON_DIR = ../asm/common

APP_EXE  = boot
APP_SRC  = start.S crc.S $(ASM_COMMON_DIR)/uart.S

RISCV_GCC_OPTS = -nostartfiles -nostdlib -Ttext 0x00001000 -march=$(MARCH) -mabi=$(MABI) -O0

.DELETE_ON_ERROR:

.PHONY: all clean
all: $(APP_EXE).elf $(APP_EXE).bin $(APP_EXE).debug

$(APP_EXE).elf: $(APP_SRC)
	$(RISCV_GCC) $(RISCV_GCC_OPTS) $^ -o $@

$(APP_EXE).bin: $(APP_EXE).elf
	$(RISCV_OBJCOPY) -O binary $^ $@

$(APP_EXE).debug: $(APP_EXE).elf
	$(RISCV_OBJDUMP) $^ --source > $@

clean:
	rm -f $(APP_EXE).elf $(APP_EXE).bin $(APP_EXE).debug
