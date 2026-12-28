SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
PYTHON ?= python3
IVERILOG ?= iverilog
VVP ?= vvp
YOSYS ?= yosys
VERILATOR ?= verilator
TILE ?= 4
DATA_W ?= 8
ACC_W ?= 32
K_W ?= 8
COUNT ?= 100
SEED ?= 2026
BUILD := build/t$(TILE)_d$(DATA_W)_a$(ACC_W)_k$(K_W)
RTL := rtl/tensor_tile.sv
TB := tb/tb_tensor_tile.sv
.PHONY: all model test regression synth lint clean
all: regression synth
model:
	$(PYTHON) -m unittest discover -s model -v
test: model
	mkdir -p $(BUILD)
	$(PYTHON) model/reference.py --out $(BUILD)/vectors.txt --tile $(TILE) --data-w $(DATA_W) --acc-w $(ACC_W) --k-w $(K_W) --count $(COUNT) --seed $(SEED) | tee $(BUILD)/vectors.log
	$(IVERILOG) -g2012 -Wall -s tb_tensor_tile -Ptb_tensor_tile.TILE=$(TILE) -Ptb_tensor_tile.DATA_W=$(DATA_W) -Ptb_tensor_tile.ACC_W=$(ACC_W) -Ptb_tensor_tile.K_W=$(K_W) -o $(BUILD)/sim $(RTL) $(TB)
	$(VVP) $(BUILD)/sim +vectors=$(BUILD)/vectors.txt +wave=$(BUILD)/wave.vcd | tee $(BUILD)/simulation.log
regression:
	$(MAKE) test TILE=4 DATA_W=8 ACC_W=32
	$(MAKE) test TILE=2 DATA_W=8 ACC_W=16
	$(MAKE) test TILE=3 DATA_W=4 ACC_W=24
	$(MAKE) test TILE=1 DATA_W=8 ACC_W=32
lint:
	$(VERILATOR) --lint-only -Wall --top-module tensor_tile $(RTL)
synth:
	mkdir -p $(BUILD)
	$(YOSYS) -Q -p 'read_verilog -sv $(RTL); hierarchy -check -top tensor_tile -chparam TILE $(TILE) -chparam DATA_W $(DATA_W) -chparam ACC_W $(ACC_W) -chparam K_W $(K_W); synth -top tensor_tile; check -assert; stat; write_json $(BUILD)/netlist.json' | tee $(BUILD)/synthesis.log
clean:
	rm -rf build
