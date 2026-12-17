## -------------------------------------------------------------
# I2C IP UVM testbench, Synopsys VCS with UVM 1.2.
# Example: make TESTNAME=write_test
#          make run TESTNAME=read_test SEED=random
#          make regress
## -------------------------------------------------------------
.DEFAULT_GOAL := all
.PHONY: all build run wave regress clean help

TB_NAME   ?= testbench
TESTNAME  ?= i2c_base_test
VERBOSITY ?= UVM_LOW
RUNARG    ?=
SEED      ?= 1
COV       ?= OFF
VCS       ?= vcs

ifeq ($(strip $(SEED)),random)
  override SEED := $(shell date +%s)
endif

ifeq ($(COV),ON)
  CMP_COV_OPT := -cm line+cond+fsm+tgl+branch
  SIM_COV_OPT  = -cm line+cond+fsm+tgl+branch -cm_name $(TESTNAME)_$(SEED)
endif

BUILD_DIR := build
LOG_DIR   := log
SIMV      := $(BUILD_DIR)/simv

VCS_OPTS := -full64 -sverilog -ntb_opts uvm-1.2 -timescale=1ns/1ps \
            -debug_access+all -top $(TB_NAME) $(CMP_COV_OPT) \
            +define+UVM_OBJECT_MUST_HAVE_CONSTRUCTOR

all: build run

build:
	mkdir -p $(BUILD_DIR) $(LOG_DIR)
	$(VCS) $(VCS_OPTS) -f compile.f -Mdir=$(BUILD_DIR)/csrc -o $(SIMV) \
		-l $(LOG_DIR)/compile.log

run:
	mkdir -p $(LOG_DIR)
	./$(SIMV) +UVM_TESTNAME=$(TESTNAME) +UVM_VERBOSITY=$(VERBOSITY) \
		+ntb_random_seed=$(SEED) $(SIM_COV_OPT) $(RUNARG) \
		-l $(LOG_DIR)/$(TESTNAME)_$(SEED).log
	ln -sf $(LOG_DIR)/$(TESTNAME)_$(SEED).log run.log
	grep -q "TEST PASSED" $(LOG_DIR)/$(TESTNAME)_$(SEED).log

# Same run with i2c.vcd in sim/.
wave: RUNARG += +dump_vcd
wave: run

# Every tc_list entry of regress.cfg, run_times seeds each, then a summary.
regress: build
	@rm -f $(LOG_DIR)/regress.rpt
	@awk '/^tc_list/{on=1;next} on&&/^}/{on=0} on&&NF{gsub(/[ \t;]/,""); split($$0,f,","); \
		n=f[2]; sub(/run_times=/,"",n); print f[1], n}' regress.cfg | \
	while read tc n; do \
		i=0; while [ $$i -lt $$n ]; do \
			seed=$$(( $$(date +%s) + i )); \
			$(MAKE) --no-print-directory run TESTNAME=$$tc SEED=$$seed > /dev/null 2>&1; \
			if grep -q "TEST PASSED" $(LOG_DIR)/$${tc}_$$seed.log; then r=PASS; else r=FAIL; fi; \
			printf '%-24s seed=%-12s %s\n' $$tc $$seed $$r | tee -a $(LOG_DIR)/regress.rpt; \
			i=$$((i+1)); \
		done; \
	done
	@printf 'PASS %s / %s\n' "$$(grep -c PASS $(LOG_DIR)/regress.rpt)" \
		"$$(wc -l < $(LOG_DIR)/regress.rpt)" | tee -a $(LOG_DIR)/regress.rpt
	@! grep -q FAIL $(LOG_DIR)/regress.rpt

clean:
	rm -rf $(BUILD_DIR) $(LOG_DIR) run.log i2c.vcd ucli.key vc_hdrs.h *.daidir csrc simv.vdb

help:
	@echo ""
	@echo "****************************************"
	@echo "** make build   : compile RTL and UVM testbench (log/compile.log)"
	@echo "** make run     : run TESTNAME (log/<test>_<seed>.log, link run.log)"
	@echo "** make all     : build and run"
	@echo "** make wave    : run with +dump_vcd (sim/i2c.vcd)"
	@echo "** make regress : run every test in regress.cfg (log/regress.rpt)"
	@echo "** make clean   : remove generated files"
	@echo "** Options: TESTNAME=<test> SEED=<n|random> VERBOSITY=UVM_HIGH COV=ON RUNARG=+..."
	@echo "****************************************"
	@echo ""
