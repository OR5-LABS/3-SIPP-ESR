# ============================================================================
# 3-SIPP-ESR Top-Level Makefile
# ============================================================================

SHELL := /usr/bin/env bash
PYTHON ?= python3

.PHONY: all sim cosim rvfi zcb trig trigger directed debug priv axi rtos rtos-suite test fpga clean help

all: sim

sim:
	./build.sh sim

cosim:
	./build.sh cosim

rvfi:
	./build.sh rvfi

zcb:
	./build.sh zcb

directed:
	./build.sh directed

trigger:
	./build.sh trigger

trig:
	./build.sh trig

priv:
	./build.sh priv

axi:
	./build.sh axi

rtos:
	./build.sh rtos

rtos-suite:
	./build.sh rtos-suite

test: sim

fpga:
	./build.sh fpga

clean:
	./build.sh clean

help:
	@echo "3-SIPP-ESR Build System"
	@echo "Targets:"
	@echo "  make sim        - Run baseline smoke test in Verilator"
	@echo "  make test       - Run smoke test"
	@echo "  make rtos       - Build and run FreeRTOS demo"
	@echo "  make rtos-suite - Run full 5-stage RTOS verification suite"
	@echo "  make cosim      - Co-simulate against golden model"
	@echo "  make rvfi       - Run RISC-V Formal Interface check"
	@echo "  make zcb        - Run directed Zcb extension tests"
	@echo "  make trig       - Run Sdtrig hardware trigger tests"
	@echo "  make clean      - Remove build and simulation artifacts"
