WORKDIR  = work
WAVESDIR = waves
DISTDIR  = dist

GHDL = ghdl
GHDLFLAGS = --workdir=$(WORKDIR) --ieee=synopsys
GHDLXOPTS = --ieee-asserts=disable --max-stack-alloc=1024

CPU_RTL  = $(wildcard ./ips/cpu/rtl/*.vhdl)
UART_RTL = $(wildcard ./ips/uart/rtl/*.vhd)
UART_TBS = $(wildcard ./ips/uart/tbs/*.vhd)
QPE_RTL  = $(wildcard ./ips/qpe/rtl/*.vhd)
GPIO_RTL = $(wildcard ./ips/gpio/rtl/*.vhd)
SPI_RTL  = $(wildcard ./ips/spi/rtl/*.vhdl)
CPU_QPE_RTL = $(wildcard ./cpu/*.vhdl)
SOC_RTL  = $(wildcard ./soc/*.vhdl)
SOC_TBS  = $(wildcard ./tbs/*.vhdl)
TECH_DIR ?= ./tech

RTL_SRC  = $(CPU_RTL) $(UART_RTL) $(QPE_RTL) $(GPIO_RTL) $(SPI_RTL) $(CPU_QPE_RTL) $(SOC_RTL)
TBS_SRC  = $(UART_TBS) $(SOC_TBS)

TECH_SRAM = $(TECH_DIR)/sram_dp.v
RTL_PLAIN = $(filter-out ./soc/sram_dp.vhdl,$(RTL_SRC))
RTL_FILES = $(patsubst ./%,%,$(RTL_PLAIN))
ORDER     = $(WORKDIR)/order.txt
ORDER_DIR = $(WORKDIR)/order
RTL_WORK  = $(DISTDIR)/work
VLOG_WORK = $(DISTDIR)/vlog
VSIM_DIR  = $(WORKDIR)/vsim
VLOG_RAM1 = $(if $(filter 0,$(RAM1)),false,true)
VLOG_MACRO = $(if $(filter 1,$(RAM1_MACRO)),true,false)

AREA_DIR   = $(WORKDIR)/area
SYNC_DIR   = $(WORKDIR)/syncheck
AREA_DEPTH ?= 3
AREA_RAM0  = $(if $(filter 0,$(RAM0)),false,true)

area: AREA_RAM1  = $(if $(filter 1,$(RAM1)),true,false)
area: AREA_MACRO = false
area-tech: AREA_RAM1  = $(if $(filter 0,$(RAM1)),false,true)
area-tech: AREA_MACRO = true
area-tech: AREA_SRAM  = $(TECH_SRAM)

ifneq ($(filter run-verilog area-tech,$(MAKECMDGOALS)),)
ifeq ($(wildcard $(TECH_SRAM)),)
$(error run-verilog and area-tech need $(TECH_SRAM))
endif
endif

PROGRAM       ?= sw/asm/hello-world/hello-world.bin
RAM_INIT_FILE = $(if $(filter 1,$(BOOT_RAM0)),,$(PROGRAM))
RUN_CYCLES    ?= 500000
QPE_IF        ?= COP
COP            = $(if $(filter MMIO,$(QPE_IF)),false,true)

TOP_UNIT = leaf_soc_tb
TB_EXE   = $(WORKDIR)/$(TOP_UNIT)

ifeq ($(filter boot rtl-tar verilog area area-tech syn-check clean,$(MAKECMDGOALS)),)
ifeq ($(RAM1)$(BOOT_RAM0),0)
$(error RAM1=0 leaves no RAM to preload, add BOOT_RAM0=1)
endif
ifeq ($(RAM1_MACRO)$(BOOT_RAM0),0)
$(error RAM1_MACRO=0 has no preload, add BOOT_RAM0=1)
endif
ifeq ($(RAM0),0)
ifneq ($(filter 1,$(BOOT_RAM0) $(DBG) $(ROLE) $(COLL)),)
$(error RAM0=0: BOOT_RAM0, DBG, ROLE and COLL need RAM0)
endif
endif
endif

PROGRAM_NAME ?= $(basename $(notdir $(PROGRAM)))
GHW_WAVEFORM ?= $(PROGRAM_NAME).ghw
FST_WAVEFORM ?= $(PROGRAM_NAME).fst
SAMPLES_CSV  ?= $(PROGRAM_NAME).csv

ifeq ($(WAVEFORM),ghw)
GHDLXOPTS += --wave=$(WAVESDIR)/$(GHW_WAVEFORM)
endif

ifeq ($(WAVEFORM),fst)
GHDLXOPTS += --fst=$(WAVESDIR)/$(FST_WAVEFORM)
endif

GHDLXOPTS += $(if $(filter 1,$(SAMPLES)),-gSAMPLES_FILE=$(WAVESDIR)/$(SAMPLES_CSV),)
GHDLXOPTS += -gQPE_IF_COP=$(COP)
GHDLXOPTS += $(if $(RAM_INIT_FILE),-gSKIP_UART_LOAD=true,)
GHDLXOPTS += $(if $(filter 1,$(DBG)),-gDBG_TEST=true,)
GHDLXOPTS += $(if $(filter 1,$(ROLE)),-gROLE_TEST=true,)
GHDLXOPTS += $(if $(filter 1,$(BOOT_RAM0)),-gBOOT_RAM0=true,)
GHDLXOPTS += $(if $(filter 1,$(TRAP)),-gTRAP_TEST=true,)
GHDLXOPTS += $(if $(filter 1,$(COLL)),-gCOLL_TEST=true,)
GHDLXOPTS += $(if $(filter 0,$(RAM0)),-gRAM0_EN=false,)
GHDLXOPTS += $(if $(filter 0,$(RAM1)),-gRAM1_EN=false,)
GHDLXOPTS += $(if $(filter 0,$(RAM1_MACRO)),-gRAM1_MACRO=false,)

$(WORKDIR) $(WAVESDIR):
	mkdir -p $@

FORCE:

$(WORKDIR)/program.bin: FORCE | $(WORKDIR)
	@if [ -n "$(RAM_INIT_FILE)" ]; then \
	    cp -f "$(RAM_INIT_FILE)" "$@"; \
	else \
	    rm -f "$@"; \
	fi

$(WORKDIR)/.import: $(RTL_SRC) $(TBS_SRC) | $(WORKDIR)
	@$(GHDL) -i $(GHDLFLAGS) $(RTL_SRC) $(TBS_SRC)
	@touch $@

$(WORKDIR)/.make: $(WORKDIR)/.import $(WORKDIR)/program.bin
	@$(GHDL) -m $(GHDLFLAGS) -o $(TB_EXE) $(TOP_UNIT)
	@touch $@

.PHONY: run run-verilog boot rtl-tar verilog area area-tech syn-check clean
run: $(WORKDIR)/.make $(PROGRAM) | $(WAVESDIR)
	@$(TB_EXE) $(GHDLXOPTS) -gPROGRAM=$(PROGRAM) -gRUN_CYCLES=$(RUN_CYCLES)

boot:
	@$(MAKE) -s -C sw/asm/boot
	@cmp -s sw/asm/boot/boot_pkg.vhdl soc/boot_pkg.vhdl || cp sw/asm/boot/boot_pkg.vhdl soc/boot_pkg.vhdl

$(ORDER): $(RTL_PLAIN) | $(WORKDIR)
	@rm -rf $(ORDER_DIR)
	@mkdir -p $(ORDER_DIR)
	@$(GHDL) -i --workdir=$(ORDER_DIR) $(RTL_FILES)
	@$(GHDL) --elab-order -Wno-binding --workdir=$(ORDER_DIR) leaf_soc > $@.tmp
	@for f in $(RTL_FILES); do grep -qxF "$$f" $@.tmp || echo "$$f" >> $@.tmp; done
	@mv $@.tmp $@

rtl-tar: $(DISTDIR)/leaf_soc_rtl.tar

$(DISTDIR)/leaf_soc_rtl.tar: $(ORDER)
	@rm -rf $(RTL_WORK)
	@mkdir -p $(RTL_WORK)/check $(RTL_WORK)/flat
	@for f in $$(cat $(ORDER)); do \
	    b=$$(basename "$$f"); \
	    if [ -e "$(RTL_WORK)/flat/$$b" ]; then echo "rtl-tar: duplicate file name $$b" >&2; exit 1; fi; \
	    cp "$$f" "$(RTL_WORK)/flat/$$b"; \
	    echo "$$b" >> $(RTL_WORK)/flat/files.f; \
	done
	@cd $(RTL_WORK)/flat && $(GHDL) -a --workdir=../check $$(cat files.f)
	@tar -cf $@ -C $(RTL_WORK)/flat $$(cat $(RTL_WORK)/flat/files.f) files.f
	@rm -rf $(RTL_WORK)
	@echo "$@: $$(tar -tf $@ | wc -l) files"

verilog: $(DISTDIR)/leaf_soc.v
run-verilog: VLOG_MACRO = true

$(DISTDIR)/leaf_soc.v: $(DISTDIR)/leaf_soc_rtl.tar FORCE
	@rm -rf $(VLOG_WORK)
	@mkdir -p $(VLOG_WORK)
	@tar -xf $< -C $(VLOG_WORK)
	@cd $(VLOG_WORK) && $(GHDL) -a $$(cat files.f)
	@cd $(VLOG_WORK) && $(GHDL) --synth --out=verilog -gQPE_IF_COP=$(COP) -gRAM1_EN=$(VLOG_RAM1) -gRAM1_MACRO=$(VLOG_MACRO) leaf_soc > out.v 2> synth.log || { tail -20 synth.log; exit 1; }
	@mv $(VLOG_WORK)/out.v $@
	@rm -rf $(VLOG_WORK)
	@echo "$@: QPE_IF_COP=$(COP), RAM1_EN=$(VLOG_RAM1), RAM1_MACRO=$(VLOG_MACRO), $$(grep -c '^module' $@) modules"

run-verilog: $(DISTDIR)/leaf_soc.v $(TECH_SRAM) $(PROGRAM)
	@mkdir -p $(VSIM_DIR)
	@python3 scripts/ram1_hex.py $(PROGRAM) $(VSIM_DIR)
	@iverilog -g2005 -DUNIT_DELAY -DRAM1_PRELOAD -I $(TECH_DIR) -o $(VSIM_DIR)/leaf_soc_tb.vvp tbs/leaf_soc_tb.v $(DISTDIR)/leaf_soc.v $(TECH_SRAM) $(TECH_DIR)/ram.v
	@vvp -n $(VSIM_DIR)/leaf_soc_tb.vvp +cycles=$(RUN_CYCLES)

area area-tech: $(ORDER)
	@rm -rf $(AREA_DIR)
	@mkdir -p $(AREA_DIR)
	@$(GHDL) -a --workdir=$(AREA_DIR) $$(cat $(ORDER))
	@printf '%s\n' \
	    "ghdl --workdir=$(AREA_DIR) -gQPE_IF_COP=$(COP) -gRAM0_EN=$(AREA_RAM0) -gRAM1_EN=$(AREA_RAM1) -gRAM1_MACRO=$(AREA_MACRO) leaf_soc" \
	    "$(if $(AREA_SRAM),read_verilog -DSRAM_DP_BLACKBOX $(AREA_SRAM))" \
	    'hierarchy -top leaf_soc' 'synth -top leaf_soc' 'abc -g cmos2' 'opt_clean' 'stat' > $(AREA_DIR)/area.ys
	@yosys -m ghdl -q -l $(AREA_DIR)/area.log $(AREA_DIR)/area.ys > /dev/null 2>&1 || { tail -20 $(AREA_DIR)/area.log; exit 1; }
	@echo "leaf_soc$(if $(AREA_SRAM), with $(AREA_SRAM)), QPE_IF_COP=$(COP), RAM0_EN=$(AREA_RAM0), RAM1_EN=$(AREA_RAM1), RAM1_MACRO=$(AREA_MACRO)"
	@python3 scripts/area_report.py $(AREA_DIR)/area.log --depth $(AREA_DEPTH)

syn-check: $(ORDER)
	@rm -rf $(SYNC_DIR)
	@mkdir -p $(SYNC_DIR)
	@$(GHDL) -a --workdir=$(SYNC_DIR) $$(cat $(ORDER))
	@python3 scripts/syn_check.py $(SYNC_DIR)

clean:
	rm -rf $(WORKDIR) $(WAVESDIR) $(DISTDIR)
