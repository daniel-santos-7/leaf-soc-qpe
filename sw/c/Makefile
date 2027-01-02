COMMON_DIR = common
PROGRAMS := $(sort $(filter-out $(COMMON_DIR),$(patsubst %/Makefile,%,$(wildcard */Makefile))))
CLEAN    := $(addprefix clean-,$(PROGRAMS))

.PHONY: all clean list $(PROGRAMS) $(CLEAN)

all: $(PROGRAMS)

$(PROGRAMS):
	$(MAKE) -C $@

clean: $(CLEAN)

$(CLEAN):
	$(MAKE) -C $(patsubst clean-%,%,$@) clean

list:
	@echo $(PROGRAMS)
