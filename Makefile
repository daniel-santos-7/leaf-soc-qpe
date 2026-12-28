WORKDIR  = work
WAVESDIR = waves
DISTDIR  = dist

PLOT_VENV   = sw/utils/.venv
PLOT_SCRIPT = sw/utils/plot_samples.py

GHDL = ghdl
GHDLFLAGS = --workdir=$(WORKDIR) --ieee=synopsys
GHDLXOPTS = --ieee-asserts=disable --max-stack-alloc=1024

CPU_RTL  = $(wildcard ./ips/cpu/rtl/*.vhdl)
CPU_TBS  = $(wildcard ./ips/cpu/tbs/*.vhdl)
UART_RTL = $(wildcard ./ips/uart/rtl/*.vhd)
UART_TBS = $(wildcard ./ips/uart/tbs/*.vhd)
QPE_RTL  = $(wildcard ./ips/qpe/rtl/*.vhd)
QPE_TBS  = $(wildcard ./ips/qpe/tbs/*.vhd)
GPIO_RTL = $(wildcard ./ips/gpio/rtl/*.vhd)
SPI_RTL  = $(wildcard ./ips/spi/rtl/*.vhdl)
CPU_QPE_RTL = $(wildcard ./cpu/*.vhdl)
SOC_RTL  = $(wildcard ./soc/*.vhdl)
SOC_TBS  = $(wildcard ./tbs/*.vhdl)
TECH_DIR ?= ./tech

RTL_SRC  = $(CPU_RTL) $(UART_RTL) $(QPE_RTL) $(GPIO_RTL) $(SPI_RTL) $(CPU_QPE_RTL) $(SOC_RTL)
TBS_SRC  = $(UART_TBS) $(QPE_TBS) $(SOC_TBS)

TECH_SYN  = $(addprefix $(TECH_DIR)/,$(shell cat $(TECH_DIR)/syn.f 2>/dev/null))
RTL_PLAIN = $(filter-out ./soc/sram_dp.vhdl,$(RTL_SRC))
RTL_WORK  = $(DISTDIR)/work
VLOG_WORK = $(DISTDIR)/vlog
VSIM_DIR  = $(WORKDIR)/vsim
VLOG_COP  = $(if $(filter MMIO,$(QPE_IF)),false,true)
VLOG_RAM1 = $(if $(filter 0,$(RAM1)),false,true)
VLOG_MACRO = $(if $(filter 1,$(RAM1_MACRO)),true,false)
TECH_ADP  = $(filter-out %_cfg.vhdl,$(TECH_SYN))
ADP_WORK  = $(DISTDIR)/adp

AREA_DIR   = $(WORKDIR)/area
AREA_DEPTH ?= 3
AREA_COP   = $(if $(filter MMIO,$(QPE_IF)),false,true)
AREA_RAM0  = $(if $(filter 0,$(RAM0)),false,true)

area: AREA_TOP   = leaf_soc
area: AREA_FILES = $(patsubst ./%,%,$(RTL_PLAIN))
area: AREA_RAM1  = $(if $(filter 1,$(RAM1)),true,false)
area: AREA_MACRO = false
area-tech: AREA_TOP   = leaf_soc_tech
area-tech: AREA_FILES = $(patsubst ./%,%,$(RTL_SRC) $(TECH_SYN))
area-tech: AREA_RAM1  = $(if $(filter 0,$(RAM1)),false,true)
area-tech: AREA_MACRO = true

ifneq ($(origin RAM),undefined)
$(error RAM was removed: the -tech targets use the technology RAM)
endif

ifneq ($(filter verilog-tech run-verilog area-tech,$(MAKECMDGOALS)),)
ifeq ($(TECH_SYN),)
$(error verilog-tech, run-verilog and area-tech need $(TECH_DIR)/syn.f)
endif
endif

PROGRAM       ?= sw/asm/hello-world/hello-world.bin
RAM_INIT_FILE = $(if $(filter 1,$(BOOT_RAM0)),,$(PROGRAM))
RUN_CYCLES    ?= 500000
QPE_IF        ?= COP

ifneq ($(origin WGEN_IF),undefined)
$(error WGEN_IF was renamed to QPE_IF)
endif

TOP_UNIT = leaf_soc_tb

ifeq ($(filter rtl-tar verilog verilog-tech area area-tech clean,$(MAKECMDGOALS)),)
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

PROGRAM_NAME ?= $(shell basename $(PROGRAM) .bin)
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
GHDLXOPTS += $(if $(filter MMIO,$(QPE_IF)),-gQPE_IF_COP=false,)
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

# Piping GHDL into tee put tee's exit status at the end of the pipeline, so
# analysis/elaboration errors were swallowed, the stamp file was created
# anyway, and `make run` reported success on a design that never built.
$(WORKDIR)/.import: $(RTL_SRC) $(TBS_SRC) | $(WORKDIR)
	@$(GHDL) -i $(GHDLFLAGS) $(RTL_SRC) $(TBS_SRC)
	@touch $@

$(WORKDIR)/.make: $(WORKDIR)/.import $(WORKDIR)/program.bin
	@$(GHDL) -m $(GHDLFLAGS) $(TOP_UNIT)
	@touch $@

.PHONY: run run-verilog plot rtl-tar verilog verilog-tech area area-tech clean
run: $(WORKDIR)/.make $(PROGRAM) | $(WAVESDIR)
ifneq ($(RAM_INIT_FILE),)
	@$(GHDL) -r $(GHDLFLAGS) $(TOP_UNIT) $(GHDLXOPTS) -gPROGRAM=$(PROGRAM) -gSKIP_UART_LOAD=true -gRUN_CYCLES=$(RUN_CYCLES)
else
	@$(GHDL) -r $(GHDLFLAGS) $(TOP_UNIT) $(GHDLXOPTS) -gPROGRAM=$(PROGRAM) -gRUN_CYCLES=$(RUN_CYCLES)
endif

$(PLOT_VENV)/bin/python3: sw/utils/requirements.txt
	python3 -m venv $(PLOT_VENV)
	$(PLOT_VENV)/bin/python3 -m pip install -q -r $<

# Runs the simulation with sample capture forced on, then plots
# waves/<program>.csv -> waves/<program>.png.
plot: SAMPLES := 1
plot: run $(PLOT_VENV)/bin/python3
	$(PLOT_VENV)/bin/python3 $(PLOT_SCRIPT) $(WAVESDIR)/$(SAMPLES_CSV)

rtl-tar: $(DISTDIR)/leaf_soc_rtl.tar

$(DISTDIR)/leaf_soc_rtl.tar: $(RTL_PLAIN)
	@rm -rf $(RTL_WORK)
	@mkdir -p $(RTL_WORK)/order $(RTL_WORK)/check $(RTL_WORK)/flat
	@$(GHDL) -i --workdir=$(RTL_WORK)/order $(patsubst ./%,%,$^)
	@$(GHDL) --elab-order -Wno-binding --workdir=$(RTL_WORK)/order leaf_soc > $(RTL_WORK)/order.txt
	@for f in $(patsubst ./%,%,$^); do \
	    grep -qxF "$$f" $(RTL_WORK)/order.txt || echo "$$f" >> $(RTL_WORK)/order.txt; \
	done
	@for f in $$(cat $(RTL_WORK)/order.txt); do \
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
verilog-tech run-verilog: VLOG_MACRO = true
verilog-tech: $(DISTDIR)/leaf_soc.v $(DISTDIR)/sram_dp_tech.v

$(DISTDIR)/leaf_soc.v: $(DISTDIR)/leaf_soc_rtl.tar FORCE
	@rm -rf $(VLOG_WORK)
	@mkdir -p $(VLOG_WORK)
	@tar -xf $< -C $(VLOG_WORK)
	@cd $(VLOG_WORK) && $(GHDL) -a $$(cat files.f)
	@cd $(VLOG_WORK) && $(GHDL) --synth --out=verilog -gQPE_IF_COP=$(VLOG_COP) -gRAM1_EN=$(VLOG_RAM1) -gRAM1_MACRO=$(VLOG_MACRO) leaf_soc > out.v 2> synth.log || { tail -20 synth.log; exit 1; }
	@mv $(VLOG_WORK)/out.v $@
	@rm -rf $(VLOG_WORK)
	@echo "$@: QPE_IF_COP=$(VLOG_COP), RAM1_EN=$(VLOG_RAM1), RAM1_MACRO=$(VLOG_MACRO), $$(grep -c '^module' $@) modules"

$(DISTDIR)/sram_dp_tech.v: soc/sram_dp.vhdl $(TECH_ADP)
	@rm -rf $(ADP_WORK)
	@mkdir -p $(ADP_WORK)
	@$(GHDL) -a --workdir=$(ADP_WORK) $^
	@$(GHDL) --synth --workdir=$(ADP_WORK) --out=verilog -Wno-binding -gADDR_BITS=11 -gDATA_BITS=16 sram_dp > $(ADP_WORK)/out.v 2> $(ADP_WORK)/synth.log || { tail -20 $(ADP_WORK)/synth.log; exit 1; }
	@sed 's/^module sram_dp$$/module sram_dp #(parameter ADDR_BITS = 11, parameter DATA_BITS = 16)/' $(ADP_WORK)/out.v > $@
	@grep -q '^module sram_dp #' $@ || { echo "$@: sram_dp header not found" >&2; rm -f $@; exit 1; }
	@rm -rf $(ADP_WORK)
	@echo "$@: sram_dp for the technology cell"

run-verilog: $(DISTDIR)/leaf_soc.v $(DISTDIR)/sram_dp_tech.v $(PROGRAM)
	@mkdir -p $(VSIM_DIR)
	@python3 scripts/ram1_hex.py $(PROGRAM) $(VSIM_DIR)
	@iverilog -g2005 -DUNIT_DELAY -DRAM1_PRELOAD -I $(TECH_DIR) -o $(VSIM_DIR)/leaf_soc_tb.vvp tbs/leaf_soc_tb.v $(DISTDIR)/leaf_soc.v $(DISTDIR)/sram_dp_tech.v $(TECH_DIR)/ram.v
	@vvp -n $(VSIM_DIR)/leaf_soc_tb.vvp +cycles=$(RUN_CYCLES)

area area-tech:
	@rm -rf $(AREA_DIR)
	@mkdir -p $(AREA_DIR)
	@$(GHDL) -i --workdir=$(AREA_DIR) $(AREA_FILES)
	@$(GHDL) --elab-order -Wno-binding --workdir=$(AREA_DIR) $(AREA_TOP) > $(AREA_DIR)/order.txt
	@for f in $(AREA_FILES); do \
	    grep -qxF "$$f" $(AREA_DIR)/order.txt || echo "$$f" >> $(AREA_DIR)/order.txt; \
	done
	@$(GHDL) -a --workdir=$(AREA_DIR) $$(cat $(AREA_DIR)/order.txt)
	@printf '%s\n' \
	    "ghdl --workdir=$(AREA_DIR) -gQPE_IF_COP=$(AREA_COP) -gRAM0_EN=$(AREA_RAM0) -gRAM1_EN=$(AREA_RAM1) -gRAM1_MACRO=$(AREA_MACRO) $(AREA_TOP)" \
	    'hierarchy -top leaf_soc' 'synth -top leaf_soc' 'abc -g cmos2' 'opt_clean' 'stat' > $(AREA_DIR)/area.ys
	@yosys -m ghdl -q -l $(AREA_DIR)/area.log $(AREA_DIR)/area.ys > /dev/null 2>&1 || { tail -20 $(AREA_DIR)/area.log; exit 1; }
	@echo "$(AREA_TOP), QPE_IF_COP=$(AREA_COP), RAM0_EN=$(AREA_RAM0), RAM1_EN=$(AREA_RAM1), RAM1_MACRO=$(AREA_MACRO)"
	@python3 scripts/area_report.py $(AREA_DIR)/area.log --depth $(AREA_DEPTH)

clean:
	$(GHDL) clean --workdir=$(WORKDIR)
	rm -rf .import .make $(WORKDIR) $(WAVESDIR) $(DISTDIR) $(PLOT_VENV)
