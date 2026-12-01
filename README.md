# ECE 4375 Microprocessor Architecture - Verilog Projects

Verilog projects from ECE 4375 at Texas Tech University (Fall 2026). Each project builds a piece of hardware, and the final project combines the register file, ALU, ROM and RAM into a **4-stage pipelined CPU** with data forwarding and branch flushing.

Every module ships with a self-checking testbench. Each testbench compares the design against a reference model and ends with a PASS/FAIL summary.

<p align="center">
  <img src="05-pipelined-cpu/datapath.png" width="85%" alt="Pipelined CPU datapath">
</p>

## Projects

| Folder | Project | What it is | Testbench result |
|---|---|---|---|
| [`01-vending-machine`](01-vending-machine) | Vending machine controller | Coin counter, beverage dispenser and change dispenser (quarters, dimes, nickels) with cancel, busy and coin-reject logic | 21 tests passed |
| [`02-register-file`](02-register-file) | Register file | 32 x 32-bit register file with two read buses and synchronous reset | 11 tests, 4,684 checks |
| [`03-alu`](03-alu) | ALU | 32-bit ALU with Z, N, C and V condition codes | 10 tests, 3,221 checks |
| [`04-rom-ram`](04-rom-ram) | ROM and RAM | ROM with active-low chip select, plus a RAM with a bidirectional (tri-state) data bus | 5 + 7 tests |
| [`05-pipelined-cpu`](05-pipelined-cpu) | **Final project: pipelined CPU** | 4-stage IF/ID/EX/WB pipeline running a custom 49-bit instruction set | 7 tests, 2,363 checks |

## Final project: 4-stage pipelined CPU

- **Pipeline:** IF -> ID -> EX -> WB. Loads and stores use direct addressing and complete in EX, so no separate MEM stage is needed.
- **Data hazards:** a hazard unit forwards EX/WB results into ID and EX. The CPU never stalls for data, including on load-use.
- **Control hazards:** branches resolve in EX. A taken branch flushes the two instructions behind it, at a cost of 2 cycles.
- **Memory:** 32 x 32 register file, 64 x 49 instruction ROM and 128 x 32 data RAM on a bidirectional bus.
- **Verification:** the testbench includes a reference model of the instruction set. Every completed instruction is checked against it, followed by all 32 registers and all 128 RAM words. The tests cover hazards, flushed branches, mid-program reset and the RAM bus protocol on every clock edge.

<p align="center">
  <img src="05-pipelined-cpu/pipeline_timing.png" width="85%" alt="Pipeline timing showing forwarding and a branch flush">
</p>

See [`05-pipelined-cpu/README.txt`](05-pipelined-cpu/README.txt) for the instruction format, design details and test descriptions.

## Running the testbenches

You need [Icarus Verilog](https://steveicarus.github.io/iverilog/) (tested with 12.0). From inside a project folder:

```sh
# Pipelined CPU (cpu_tb.v includes the other files)
cd 05-pipelined-cpu
iverilog -o cpu.vvp cpu_tb.v
vvp cpu.vvp

# Register file (compile both files)
cd 02-register-file
iverilog -o rf.vvp registerFile_tb.v registerFile.v
vvp rf.vvp
```

The other testbenches (`main_tb.v`, `alu_tb.v`, `rom_tb.v`, `ram_tb.v`) run the same way as the CPU. Waveforms are written as `.vcd` files and can be opened in GTKWave.

## Author

Nicholas Soliz - Computer Engineering, Texas Tech University
