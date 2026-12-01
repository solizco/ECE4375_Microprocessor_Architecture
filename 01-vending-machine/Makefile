# Makefile - Nicholas Soliz - ECE4375/5375 Project 1 (Icarus Verilog)
#   make        compile and run all tests
#   make sim    same as make
#   make wave   open the waveform in GTKWave (runs the simulation first)
#   make clean  remove generated files

SRCS = main_tb.v main.v coinCounter.v bevDispenser.v chgDispenser.v

all: sim

project1.vvp: $(SRCS)
	iverilog -o project1.vvp main_tb.v

sim: project1.vvp
	vvp project1.vvp

wave: sim
	gtkwave project1.vcd

clean:
	rm -f project1.vvp project1.vcd

.PHONY: all sim wave clean
