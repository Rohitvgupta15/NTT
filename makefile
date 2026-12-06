rtl_4 :
	vcs -full64 -sverilog  package.sv ntt_4point.v  -o simv  && ./simv

clean : 
	  rm -rf *.vcd *.log simv* *.key csrc *.daidir

rtl_2 :
	vcs -full64 -sverilog  package.sv ntt_2point.v  -o simv  && ./simv
sram :
	vcs -full64 -sverilog +define+ARM_UD_MODEL SRAM_256_12.v tb_sram.v -o simv_sram && ./simv_sram

ntt256 :
	vcs -full64 -sverilog -timescale=1ns/1ps package.sv ntt_256point.v tb_ntt_256point.v -o simv_ntt256 && ./simv_ntt256

ntt256_pipeline :
	vcs -full64 -sverilog -timescale=1ns/1ps package.sv ntt_256pipelined.v tb_ntt_256point.v -o simv_ntt256 && ./simv_ntt256

ntt256_sram :
	vcs -full64 -sverilog -timescale=1ns/1ps +define+ARM_UD_MODEL package.sv ntt_256_pipelined_sram.v tb_ntt_256_pipelined_sram.v -o simv_ntt256_sram && ./simv_ntt256_sram

coef :
	vcs -full64 -sverilog +define+ARM_UD_MODEL rf_sp_128.v coefficient_mem.v tb_coefficient_mem.v -o simv_coef && ./simv_coef

twiddle :
	vcs -full64 -sverilog -timescale=1ns/1ps package.sv twiddle_factor_mem.v rf_sp_128.v tb_twiddle_factor_mem.v -o simv_twiddle_mem && ./simv_twiddle_mem