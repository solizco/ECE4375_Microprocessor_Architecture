#!/bin/sh
# run.sh - Nicholas Soliz - ECE4375/5375 Project 1
# Compile and run the testbench with Icarus Verilog (Linux/macOS).
# Usage: sh run.sh
cd "$(dirname "$0")" || exit 1
iverilog -o project1.vvp main_tb.v || exit 1
vvp project1.vvp
