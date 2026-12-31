ROOT_DIR       = ..
SW_DIR         = sw
UTILS_DIR      = utils

COREMARK_DIR   = coremark
COREMARK_BIN   = $(SW_DIR)/$(COREMARK_DIR)/coremark.bin
CORE_DEBUG    ?= 1
SW_ITERATIONS ?= 1000
QUICK_CYCLES   = 75000000

LOG_DIR        = logs
LOG_FILE       = $(LOG_DIR)/coremark-$(shell date +%Y%m%d-%H%M%S).log
LOG_LATEST     = $(LOG_DIR)/coremark-latest.log

BOOT_DIR       = boot
BOOT_BIN       = $(BOOT_DIR)/boot.bin
BOOT_PKG       = $(BOOT_DIR)/boot_pkg.vhd
BOOT_PY        = $(UTILS_DIR)/boot.py
ROM_SIZE       = 512

LOAD_BIN_PY    = $(UTILS_DIR)/load_bin.py
BIN           ?= ./c/hello-world/hello-world.bin
PORT          ?= /dev/ttyUSB0
BAUD          ?= 115200

.DELETE_ON_ERROR:

.PHONY: all coremark run run-quick boot upload monitor clean

all: coremark run

coremark:
	$(MAKE) -C $(COREMARK_DIR) CORE_DEBUG=$(CORE_DEBUG) SW_ITERATIONS=$(SW_ITERATIONS)

run: coremark
	@mkdir -p $(LOG_DIR)
	$(MAKE) -C $(ROOT_DIR) run PROGRAM=$(COREMARK_BIN) 2>&1 | tee $(LOG_FILE)
	@ln -sf $(notdir $(LOG_FILE)) $(LOG_LATEST)
	@echo "Log saved: $(LOG_FILE)"

run-quick: coremark
	@mkdir -p $(LOG_DIR)
	$(MAKE) -C $(ROOT_DIR) run PROGRAM=$(COREMARK_BIN) RUN_CYCLES=$(QUICK_CYCLES) 2>&1 | tee $(LOG_FILE)
	@ln -sf $(notdir $(LOG_FILE)) $(LOG_LATEST)
	@echo "Log saved: $(LOG_FILE) (quick mode)"

boot:
	$(MAKE) -C $(BOOT_DIR)
	$(MAKE) $(BOOT_PKG)

$(BOOT_PKG): $(BOOT_PY) $(BOOT_BIN)
	python3 $(BOOT_PY) $(BOOT_BIN) $(ROM_SIZE) > $@

upload: $(BIN)
	python3 $(LOAD_BIN_PY) $(PORT) $(BIN) $(BAUD)

monitor:
	python3 -m serial.tools.miniterm $(PORT) $(BAUD) --eol LF

clean:
	$(MAKE) -C $(COREMARK_DIR) clean
	$(MAKE) -C $(BOOT_DIR) clean
	rm -f $(BOOT_PKG)
	rm -rf $(LOG_DIR)
