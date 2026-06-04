# Simulation build for the combination-lock RTL using Icarus Verilog.
#
#   make test   compile + run the self-checking testbench
#   make lint   parse-check both RTL files (incl. the board wrapper)
#   make clean  remove build artifacts

IVERILOG ?= iverilog
VVP      ?= vvp
BUILD    := build

RTL      := rtl/combo.sv
WRAPPER  := rtl/combo_selftest_top.sv
TB       := tb/combo_tb.sv

.PHONY: all test lint clean

all: test

test: $(BUILD)/combo_tb
	$(VVP) $(BUILD)/combo_tb

$(BUILD)/combo_tb: $(RTL) $(TB) | $(BUILD)
	$(IVERILOG) -g2012 -Wall -o $@ $(RTL) $(TB)

# Elaborate the synthesizable design (core + board wrapper) without simulating,
# to catch syntax/elaboration errors in the wrapper too.
lint: | $(BUILD)
	$(IVERILOG) -g2012 -Wall -t null -s combo_selftest_top $(RTL) $(WRAPPER)
	@echo "lint OK"

$(BUILD):
	mkdir -p $(BUILD)

clean:
	rm -rf $(BUILD) *.vcd
