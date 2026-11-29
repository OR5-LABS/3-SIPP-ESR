# dv/cocotb/Makefile — cocotb + Verilator verification for 3-SIPP-ESR
TOPLEVEL_LANG = verilog
SIM ?= verilator
TOPLEVEL = three_sipp_es_soc
MODULE = test_3_sipp_esr_cocotb
override VLT_VERSION := 5.049

ROOT := $(abspath ../..)
R := $(ROOT)/rtl
C := $(ROOT)/rtl/common

VERILOG_SOURCES = \
	$(C)/three_sipp_es_pkg.sv \
	$(C)/three_sipp_es_alu.sv \
	$(C)/three_sipp_es_regfile.sv \
	$(C)/three_sipp_es_muldiv.sv \
	$(C)/three_sipp_es_csr.sv \
	$(C)/three_sipp_es_rvc.sv \
	$(C)/three_sipp_es_immgen.sv \
	$(C)/three_sipp_es_branch.sv \
	$(C)/three_sipp_es_decode.sv \
	$(C)/three_sipp_es_pmp.sv \
	$(R)/three_sipp_es_axi_lite.sv \
	$(R)/three_sipp_es_uart.sv \
	$(R)/three_sipp_es_debug.sv \
	$(R)/three_sipp_es_core.sv \
	$(R)/three_sipp_es_soc.sv

EXTRA_ARGS += -I$(C) -I$(R) \
	--timing --coverage-line \
	-Wno-fatal -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-UNUSEDSIGNAL -Wno-PINMISSING -Wno-CASEINCOMPLETE -Wno-TIMESCALEMOD

PLUSARGS += +verilator+coverage+file+$(ROOT)/sim/cov_cocotb.dat

include $(shell cocotb-config --makefiles)/Makefile.sim
