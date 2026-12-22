ROOT  := $(abspath ..)
LEAF  := $(ROOT)/ips/cpu
SUITE := $(LEAF)/verif/tests
WORK  := $(CURDIR)/work

GHDL      ?= ghdl
GHDLFLAGS := --workdir=$(WORK) --ieee=synopsys
GHDLXOPTS := --ieee-asserts=disable

RISCV_PREFIX ?= riscv32-unknown-elf
CFLAGS := -nostartfiles -nostdlib -march=rv32i_zicsr -mabi=ilp32 \
          -I$(CURDIR)/tests/common -I$(ROOT)/sw/asm/common -I$(SUITE)/common \
          -T $(SUITE)/common/leaf.ld

SRC := $(wildcard $(LEAF)/rtl/*.vhdl) $(wildcard $(LEAF)/tbs/*.vhdl) \
       $(wildcard $(ROOT)/ips/qpe/rtl/*.vhd) $(ROOT)/soc/rtl/leaf_soc_pkg.vhdl \
       $(wildcard $(CURDIR)/rtl/*.vhdl) $(wildcard $(CURDIR)/tbs/*.vhdl)

QPE_TESTS := $(filter-out common,$(notdir $(patsubst %/,%,$(wildcard tests/*/))))
CPU_TESTS := $(filter-out common dump,$(notdir $(patsubst %/,%,$(wildcard $(SUITE)/*/))))

.PHONY: all test compare clean
all: test

$(WORK):
	mkdir -p $@

$(WORK)/.make: $(SRC) | $(WORK)
	@cd $(WORK) && $(GHDL) -i $(GHDLFLAGS) $(SRC)
	@cd $(WORK) && $(GHDL) -m $(GHDLFLAGS) qpe_core_tb
	@cd $(WORK) && $(GHDL) -m $(GHDLFLAGS) leaf_qpe_tb
	@touch $@

$(WORK)/%.bin: tests/%/main.S tests/common/test.inc $(ROOT)/sw/asm/common/qpe.inc | $(WORK)
	@$(RISCV_PREFIX)-gcc $(CFLAGS) $< -o $(WORK)/$*.elf
	@$(RISCV_PREFIX)-objcopy -O binary $(WORK)/$*.elf $@

test: $(addprefix test-,$(or $(TEST),$(QPE_TESTS)))
compare: $(addprefix compare-,$(or $(TEST),$(CPU_TESTS)))

test-%: $(WORK)/%.bin $(WORK)/.make
	@cd $(WORK) && if $(GHDL) -r $(GHDLFLAGS) qpe_core_tb $(GHDLXOPTS) -gPROGRAM=$< \
	    -gEXPECTED=$(CURDIR)/tests/$*/expected.txt $(if $(WAVE),--wave=$(WORK)/$*.ghw) \
	    > $(WORK)/$*.log 2>&1; then echo "PASS $*"; \
	    else echo "FAIL $*"; cat $(WORK)/$*.log; exit 1; fi

compare-%: $(WORK)/.make
	@rm -rf $(WORK)/suite/$* && mkdir -p $(WORK)/suite/$*
	@$(MAKE) --no-print-directory -s -C $(SUITE)/$* out.leaf.bin out.spike.signature
	@cd $(WORK) && $(GHDL) -r $(GHDLFLAGS) leaf_qpe_tb $(GHDLXOPTS) \
	    -gPROGRAM=$(SUITE)/$*/out.leaf.bin -gDUMP_FILE=$(WORK)/suite/$*/dump \
	    $(if $(WAVE),--wave=$(WORK)/suite/$*/wave.ghw)
	@cd $(WORK)/suite/$* && $(SUITE)/common/compare.sh dump $(SUITE)/$*/out.spike.signature

clean:
	rm -rf $(WORK)
