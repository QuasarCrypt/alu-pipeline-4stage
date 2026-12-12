IVERILOG ?= iverilog
VVP ?= vvp
GTKWAVE ?= gtkwave
SOURCES := rtl/alu_pipeline.v tb/alu_pipeline_tb.v

.PHONY: test wave

test: build/alu.vvp
	$(VVP) $<

build/alu.vvp: $(SOURCES) Makefile
	mkdir -p build
	$(IVERILOG) -g2012 -Wall -s alu_pipeline_tb -o $@ $(SOURCES)

build/alu.vcd: build/alu.vvp
	$(VVP) $< +vcd

wave: build/alu.vcd
	$(GTKWAVE) $<
