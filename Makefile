PROGRAM    ?= sw/asm/hello-world/hello-world.bin
RUN_CYCLES ?= 500000
QPE_IF     ?= COP
TECH_DIR   ?= tech
WAVEFORM   ?=
SAMPLES    ?=
DBG        ?=
ROLE       ?=
COLL       ?=
TRAP       ?=
BOOT_RAM0  ?=
RAM0       ?=
RAM1       ?=
RAM1_MACRO ?=
AREA_DEPTH ?= 3

on1  = $(if $(filter 1,$(1)),true,false)
off0 = $(if $(filter 0,$(1)),false,true)

COP           = $(if $(filter MMIO,$(QPE_IF)),false,true)
RAM0_EN       = $(call off0,$(RAM0))
RAM1_EN       = $(call off0,$(RAM1))
RAM_INIT_FILE = $(if $(filter 1,$(BOOT_RAM0)),,$(PROGRAM))
PROGRAM_NAME  = $(basename $(notdir $(PROGRAM)))

GHDL      = ghdl
GHDLFLAGS = --workdir=$(WORKDIR) --ieee=synopsys

WORKDIR   = work
WAVESDIR  = waves
DISTDIR   = dist
TOP_UNIT  = leaf_soc_tb
TB_EXE    = $(WORKDIR)/$(TOP_UNIT)
ORDER     = $(WORKDIR)/order.txt
ORDER_DIR = $(WORKDIR)/order
RTL_DIR   = $(WORKDIR)/rtl
RTL_LIB   = $(RTL_DIR)/work-obj93.cf
FLAT_DIR  = $(WORKDIR)/flat
FLAT_LIB  = $(FLAT_DIR)/lib/work-obj93.cf
RTL_TAR   = $(DISTDIR)/leaf_soc_rtl.tar
VLOG_OUT  = $(DISTDIR)/leaf_soc.v
VLOG_CFG  = $(WORKDIR)/vlog.cfg
VERSION   = $(shell git describe --tags --always --dirty)
REL_VLOG  = $(WORKDIR)/release/leaf_soc.v
REL_PKG   = $(DISTDIR)/leaf-soc-qpe-$(VERSION).tar.gz
VSIM_DIR  = $(WORKDIR)/vsim
VSIM_VVP  = $(VSIM_DIR)/leaf_soc_tb.vvp
VSIM_HEX  = $(foreach b,0 1 2 3,$(foreach h,lo hi,$(VSIM_DIR)/ram1_$(b)_$(h).hex))
AREA_DIR  = $(WORKDIR)/area
AREA_LOGS = $(AREA_DIR)/area.log $(AREA_DIR)/area-tech.log
SYNC_DIR  = $(WORKDIR)/syncheck
TECH_SRAM = $(TECH_DIR)/sram_dp.v

RTL_SRC = $(wildcard ips/cpu/rtl/*.vhdl) $(wildcard ips/uart/rtl/*.vhd) $(wildcard ips/qpe/rtl/*.vhd) \
          $(wildcard ips/gpio/rtl/*.vhd) $(wildcard ips/spi/rtl/*.vhdl) $(wildcard rtl/cpu/*.vhd) $(wildcard rtl/soc/*.vhd)
TBS_SRC = $(wildcard ips/uart/tbs/*.vhd) $(wildcard tbs/*.vhdl)
RTL_PLAIN = $(filter-out rtl/soc/sram_dp.vhd,$(RTL_SRC))

ifneq ($(filter run-verilog area-tech,$(MAKECMDGOALS)),)
ifeq ($(wildcard $(TECH_SRAM)),)
$(error run-verilog and area-tech need $(TECH_SRAM))
endif
endif

ifeq ($(filter boot $(RTL_TAR) verilog release area area-tech syn-check clean,$(MAKECMDGOALS)),)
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

.PHONY: run run-verilog boot verilog release area area-tech syn-check clean

$(WORKDIR) $(WAVESDIR) $(DISTDIR) $(AREA_DIR) $(SYNC_DIR) $(VSIM_DIR):
	@mkdir -p $@

FORCE:

$(ORDER): $(RTL_PLAIN) scripts/rtl_order.sh | $(WORKDIR)
	@sh scripts/rtl_order.sh $@ $(ORDER_DIR) $(RTL_PLAIN)

$(RTL_LIB): $(ORDER)
	@rm -rf $(RTL_DIR)
	@mkdir -p $(RTL_DIR)
	@$(GHDL) -a --workdir=$(RTL_DIR) $$(cat $(ORDER))

GHDLXOPTS = --ieee-asserts=disable --max-stack-alloc=1024 \
            $(if $(filter ghw,$(WAVEFORM)),--wave=$(WAVESDIR)/$(PROGRAM_NAME).ghw) \
            $(if $(filter fst,$(WAVEFORM)),--fst=$(WAVESDIR)/$(PROGRAM_NAME).fst)
TB_GENERICS = -gPROGRAM=$(PROGRAM) -gRUN_CYCLES=$(RUN_CYCLES) -gQPE_IF_COP=$(COP) \
              -gSKIP_UART_LOAD=$(if $(RAM_INIT_FILE),true,false) \
              $(if $(filter 1,$(SAMPLES)),-gSAMPLES_FILE=$(WAVESDIR)/$(PROGRAM_NAME).csv) \
              -gDBG_TEST=$(call on1,$(DBG)) -gROLE_TEST=$(call on1,$(ROLE)) \
              -gCOLL_TEST=$(call on1,$(COLL)) -gTRAP_TEST=$(call on1,$(TRAP)) \
              -gBOOT_RAM0=$(call on1,$(BOOT_RAM0)) -gRAM0_EN=$(RAM0_EN) -gRAM1_EN=$(RAM1_EN) \
              -gRAM1_MACRO=$(call off0,$(RAM1_MACRO))

$(WORKDIR)/.import: $(RTL_SRC) $(TBS_SRC) | $(WORKDIR)
	@$(GHDL) -i $(GHDLFLAGS) $(RTL_SRC) $(TBS_SRC)
	@touch $@

$(TB_EXE): $(WORKDIR)/.import
	@$(GHDL) -m $(GHDLFLAGS) -o $@ $(TOP_UNIT)
	@touch $@

$(WORKDIR)/program.bin: $(RAM_INIT_FILE) scripts/write_if_changed.sh FORCE | $(WORKDIR)
	@$(if $(RAM_INIT_FILE),sh scripts/write_if_changed.sh $@ < $(RAM_INIT_FILE),rm -f $@)

run: $(TB_EXE) $(WORKDIR)/program.bin $(PROGRAM) | $(WAVESDIR)
	@$(TB_EXE) $(GHDLXOPTS) $(TB_GENERICS)

$(FLAT_DIR)/files.f: $(ORDER) scripts/flatten.sh
	@sh scripts/flatten.sh $(FLAT_DIR) $(ORDER)

$(FLAT_LIB): $(FLAT_DIR)/files.f
	@cd $(FLAT_DIR) && $(GHDL) -a --workdir=lib $$(cat files.f)

$(RTL_TAR): $(FLAT_LIB) | $(DISTDIR)
	@tar -cf $@ -C $(FLAT_DIR) $$(cat $(FLAT_DIR)/files.f) files.f
	@echo "$@: $$(tar -tf $@ | wc -l) files"

VLOG_MACRO    = $(call on1,$(RAM1_MACRO))
VLOG_GENERICS = -gQPE_IF_COP=$(COP) -gRAM1_EN=$(RAM1_EN) -gRAM1_MACRO=$(VLOG_MACRO)

$(VLOG_CFG): scripts/write_if_changed.sh FORCE | $(WORKDIR)
	@echo "$(VLOG_GENERICS)" | sh scripts/write_if_changed.sh $@

$(VLOG_OUT): $(FLAT_LIB) $(VLOG_CFG) scripts/synth_verilog.sh | $(DISTDIR)
	@sh scripts/synth_verilog.sh $(FLAT_DIR) $@ $(VLOG_GENERICS)
	@echo "$@: QPE_IF_COP=$(COP), RAM1_EN=$(RAM1_EN), RAM1_MACRO=$(VLOG_MACRO), $$(grep -c '^module' $@) modules"

verilog: $(VLOG_OUT)

REL_GENERICS = -gQPE_IF_COP=true -gRAM1_EN=true -gRAM1_MACRO=true

$(REL_VLOG): $(FLAT_LIB) scripts/synth_verilog.sh
	@mkdir -p $(@D)
	@sh scripts/synth_verilog.sh $(FLAT_DIR) $@ $(REL_GENERICS)

$(REL_PKG): $(REL_VLOG) scripts/release.sh | $(DISTDIR)
	@sh scripts/release.sh $@ $(VERSION) $(FLAT_DIR) $(REL_VLOG) "$(REL_GENERICS)"
	@echo "$@"

release: $(REL_PKG)

run-verilog: VLOG_MACRO = true

$(VSIM_VVP): tbs/leaf_soc_tb.v $(VLOG_OUT) $(TECH_SRAM) $(TECH_DIR)/ram.v $(wildcard $(TECH_DIR)/*.vh) | $(VSIM_DIR)
	@iverilog -g2005 -DUNIT_DELAY -DRAM1_PRELOAD -I $(TECH_DIR) -o $@ $(filter %.v,$^)

$(VSIM_HEX) &: $(WORKDIR)/program.bin scripts/ram1_hex.py | $(VSIM_DIR)
	@python3 scripts/ram1_hex.py $< $(VSIM_DIR)

run-verilog: $(VSIM_VVP) $(VSIM_HEX)
	@vvp -n $(VSIM_VVP) +cycles=$(RUN_CYCLES)

area:      AREA_RAM1  = $(call on1,$(RAM1))
area:      AREA_MACRO = false
area-tech: AREA_RAM1  = $(RAM1_EN)
area-tech: AREA_MACRO = true
area-tech: AREA_SRAM  = $(TECH_SRAM)
AREA_YS = "ghdl --workdir=$(RTL_DIR) -gQPE_IF_COP=$(COP) -gRAM0_EN=$(RAM0_EN) -gRAM1_EN=$(AREA_RAM1) -gRAM1_MACRO=$(AREA_MACRO) leaf_soc" \
          "$(if $(AREA_SRAM),read_verilog -DSRAM_DP_BLACKBOX $(AREA_SRAM))" \
          'hierarchy -top leaf_soc' 'synth -top leaf_soc' 'abc -g cmos2' 'opt_clean' 'stat'

$(AREA_LOGS:.log=.ys): scripts/write_if_changed.sh FORCE | $(AREA_DIR)
	@printf '%s\n' $(AREA_YS) | sh scripts/write_if_changed.sh $@

$(AREA_LOGS): %.log: %.ys $(RTL_LIB)
	@yosys -m ghdl -q -l $@.tmp $< > /dev/null 2>&1 || { tail -20 $@.tmp; exit 1; }
	@mv $@.tmp $@

$(AREA_DIR)/area-tech.log: $(TECH_SRAM)

area area-tech: %: $(AREA_DIR)/%.log scripts/area_report.py
	@echo "leaf_soc$(if $(AREA_SRAM), with $(AREA_SRAM)), QPE_IF_COP=$(COP), RAM0_EN=$(RAM0_EN), RAM1_EN=$(AREA_RAM1), RAM1_MACRO=$(AREA_MACRO)"
	@python3 scripts/area_report.py $< --depth $(AREA_DEPTH)

$(SYNC_DIR)/report.txt: $(RTL_LIB) scripts/syn_check.py | $(SYNC_DIR)
	@python3 scripts/syn_check.py $(RTL_DIR) $(SYNC_DIR) > $@.tmp
	@mv $@.tmp $@

syn-check: $(SYNC_DIR)/report.txt
	@cat $<

boot:
	@$(MAKE) -s -C sw/asm/boot
	@cmp -s sw/asm/boot/boot_pkg.vhd rtl/soc/boot_pkg.vhd || cp sw/asm/boot/boot_pkg.vhd rtl/soc/boot_pkg.vhd

clean:
	rm -rf $(WORKDIR) $(WAVESDIR) $(DISTDIR)
