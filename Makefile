# ---------------------------------------------------------------------------
# NTT-256 (ML-KEM, q = 3329) simulation flow
#   Run every target from the repo root: testbenches read data/ and write build/.
#   Example:  make ntt256_sram     |  make gen  |  make clean
# ---------------------------------------------------------------------------

BUILD   := build
INCDIRS := +incdir+rtl/arith+rtl/core+macros
VCS     := vcs -full64 -sverilog -timescale=1ns/1ps $(INCDIRS) -Mdir=$(BUILD)/csrc
MODEL   := +define+ARM_UD_MODEL
PKG     := rtl/core/package.sv

# $(call run,<name>,<vcs args>) : compile into build/simv_<name>, run it, log to build/<name>.log
define run
	@mkdir -p $(BUILD)
	$(VCS) $(2) -o $(BUILD)/simv_$(1) -l $(BUILD)/$(1)_compile.log
	./$(BUILD)/simv_$(1) -l $(BUILD)/$(1).log
endef

.PHONY: all help gen ntt256_sram coef twiddle sram ntt256 ntt256_pipeline rtl_2 rtl_4 clean

all: ntt256_sram

help:
	@echo "Main design:"
	@echo "  ntt256_sram      pipelined NTT-256 with RF macros (rtl/core/ntt_256_pipelined_sram.v)"
	@echo "Unit tests:"
	@echo "  coef             coefficient_mem (2 parity banks)"
	@echo "  twiddle          twiddle_factor_mem"
	@echo "  sram             SRAM_256_12 macro"
	@echo "Prototypes (rtl/prototypes):"
	@echo "  ntt256  ntt256_pipeline  rtl_2  rtl_4"
	@echo "Other:"
	@echo "  gen              regenerate random input/golden data in data/"
	@echo "  clean            remove build/ and stray simulator output"

# ---- main design ----------------------------------------------------------
ntt256_sram:
	$(call run,ntt256_sram,$(MODEL) $(PKG) rtl/core/ntt_256_pipelined_sram.v tb/tb_ntt_256_pipelined_sram.v)

# ---- unit tests -----------------------------------------------------------
coef:
	$(call run,coef,$(MODEL) macros/rf_sp_128.v rtl/core/coefficient_mem.v tb/tb_coefficient_mem.v)

twiddle:
	$(call run,twiddle,$(PKG) rtl/core/twiddle_factor_mem.v macros/rf_sp_128.v tb/tb_twiddle_factor_mem.v)

sram:
	$(call run,sram,$(MODEL) macros/SRAM_256_12.v tb/tb_sram.v)

# ---- prototypes -----------------------------------------------------------
ntt256:
	$(call run,ntt256,$(PKG) rtl/prototypes/ntt_256point.v tb/tb_ntt_256point.v)

ntt256_pipeline:
	$(call run,ntt256_pipeline,$(PKG) rtl/prototypes/ntt_256pipelined.v tb/tb_ntt_256point.v)

rtl_2:
	$(call run,rtl_2,$(PKG) rtl/prototypes/ntt_2point.v)

rtl_4:
	$(call run,rtl_4,$(PKG) rtl/prototypes/ntt_4point.v)

# ---- data -----------------------------------------------------------------
# WARNING: overwrites data/ntt256_input.hex, ntt256_golden.hex and the bank .bin files
gen:
	python3 scripts/input_generator.py

clean:
	rm -rf $(BUILD) csrc *.daidir simv* *.vcd *.log *.key ucli.key vc_hdrs.h
