/*

Name: Nicholas Soliz
Assignment: Final Project

*/

ECE4375 Microprocessor Architecture - Final Project
4-stage pipelined CPU (undergraduate version: 32-bit RAM data bus)

------------------------------------------------------------------------
RUN (Icarus Verilog, from inside this folder)
------------------------------------------------------------------------
  iverilog -o cpu.vvp cpu_tb.v
  vvp cpu.vvp

cpu_tb.v includes cpu.v, rom.v and ram.v; cpu.v includes alu.v,
registerFile.v, decoder.v, hazardUnit.v and defines.v. So only the
testbench needs to be compiled. Compiling all the .v files together also
works (every file has an include guard).
Waveforms: cpu.vcd (gtkwave cpu.vcd). Every register is in the waveform
as cpu_tb.u_cpu.u_regfile.g_reg[n].value (n = 0..31).

The run ends with:
  ALL 7 TESTS PASSED (2367 checks, 0 errors)

------------------------------------------------------------------------
RUNNING A DIFFERENT PROGRAM
------------------------------------------------------------------------
The program is in rom.v, between the PROGRAM START and PROGRAM END
markers. Assemble with the course assembler (crASM prog.asm prog.coe),
number its lines DATA[0], DATA[1], ... and paste them there in place of
the default program, for example:
        DATA[0]=49'h1001ABCDEF12;
        DATA[1]=49'h140100000200;
Test T1 runs whatever program is in rom.v: it prints every instruction
as it completes (cycle, PC, instruction, register/RAM result), checks each
one against a reference model of the instruction set, and prints the final
register file. Tests T2-T7 use the built-in programs and run the same way
no matter what is pasted into rom.v.

------------------------------------------------------------------------
FILES
------------------------------------------------------------------------
  cpu_tb.v        testbench / motherboard: clock, reset, CPU, ROM, RAM
                  (project figure); reference model and all tests
  cpu.v           the CPU: pipeline registers, muxes, RAM bus control;
                  contains the ALU, decoder, register file, hazard unit
  decoder.v       instruction decoder (49-bit input)
  hazardUnit.v    hazard detection: forwarding selects and branch flush
  alu.v           ALU with Z N C V status register (Project 3, unchanged)
  registerFile.v  32 x 32 register file (Project 2, unchanged)
  rom.v           ROM 64 x 49 (Project 4, resized); holds the program
  ram.v           RAM 128 x 32 (Project 4, resized); bidirectional bus
  defines.v       shared constants: widths, sizes, fields, opcodes, modes
  datapath.png         datapath diagram (required; 11x17 at 300 dpi)
  pipeline_timing.png  supplementary: pipeline timing of main.asm from the
                       simulation (forwarding and a taken-branch flush)
  programs/       assembly source of the test programs (main.asm is the
                  default program in rom.v)

------------------------------------------------------------------------
INSTRUCTION FORMAT (from the assembler, crASM parser.c)
------------------------------------------------------------------------
  [48:44] opcode  [43:42] mode  [41:37] src  [36:32] dst  [31:0] literal
  mode: 0 = immediate (#), 1 = direct ($address), 2 = register

  LD  rd, #imm        rd = imm
  LD  rd, $addr       rd = RAM[addr]
  LD  rd, rs          rd = rs
  ST  rs, $addr       RAM[addr] = rs
  ADD/SUB/AND/OR/XOR/SL/SR  rd, rs, rt    or  rd, rs, #imm
  NOT rd, rs          rd = ~rs
  BZ / BNZ / BRA  #label   (BRA rs also works: jump to the address in rs)

  Flags follow the Project 3 ALU appendix (LD, ST and branches change no
  flags). BZ/BNZ test Z from the last instruction that set it.

------------------------------------------------------------------------
DESIGN
------------------------------------------------------------------------
Pipeline: IF -> ID -> EX -> WB (see datapath.png)
  IF : PC addresses the ROM; instruction latched in IF/ID
  ID : decoder, register file read
  EX : ALU, RAM access, branch decision
  WB : register file write

RAM access in EX: LD and ST use only direct addressing, so the RAM
address is the literal from the instruction and no address calculation
(or separate MEM stage) is needed. Loads: CS = 0, OE = 0, the word is
latched into EX/WB on the next rising edge. Stores: CS = 0, the CPU drives
the data bus, and WR = ~(store & ~clk) falls in the middle of the cycle,
when address and data are stable; the RAM writes on that falling edge
(Project 4 behavior).

Data hazards: detected by hazardUnit.v and handled by forwarding the
EX/WB result into the ID stage (instruction 2 back) and into the EX stage
(instruction 1 back). Because loads finish in EX, a load followed right
away by an instruction that uses it also needs no stall. The CPU never
stalls for data.

Control hazards: branches are resolved in EX. A taken branch flushes the
two instructions behind it (IF/ID and ID/EX become bubbles that cannot
write registers, RAM or flags) and loads the PC with the target, so a
taken branch costs 2 extra cycles; a branch that is not taken costs none.

------------------------------------------------------------------------
TESTS (cpu_tb.v)
------------------------------------------------------------------------
  T1  program in rom.v, traced and checked instruction by instruction
  T2  main.asm: every instruction and addressing mode, loop, branches
  T3  hazard.asm: dependencies 1, 2 and 3 instructions apart, load-use,
      store of a just-computed value, two writes to the same register,
      RAM addresses above 63 and above 127
  T4  branch.asm: instructions flushed in IF and in ID change nothing
      (registers, RAM, flags); a not-taken BNZ followed by BZ shows that
      branches leave Z unchanged; a store in WB (writes no register, dst
      field = r0) is not forwarded to an instruction reading r0;
      register-mode branch; back-to-back taken branches
  T5  instListV3.asm (the example listing for the project)
  T6  reset in the middle of a program clears PC, pipeline, registers
      and flags; the program then reruns correctly
  T7  RAM bus protocol on every clock edge: bus released (z) when CS = 1,
      no read while writing, never two drivers
Every program is checked against the reference model in the testbench
(each completed instruction, then all 32 registers and all 128 RAM words);
T2-T5 are also checked against final values computed separately.

------------------------------------------------------------------------
ASSUMPTIONS
------------------------------------------------------------------------
- RAM addresses use the low 7 bits of the literal (128 locations), so
  $200 in instListV3.asm reads/writes RAM location 0x200 % 128 = 0.
- r0 is an ordinary register (as in Project 2).
- The ROM is always selected (the figure has no ROM chip select line).
  It loads its program at power-on (time 0) and again whenever rst rises
  (the CPU passes rst on to the ROM), so it is never empty, even when a
  testbench holds rst high from time 0.
- rst is active high and synchronous; it clears the PC, the pipeline,
  the registers and the flags. The RAM has no reset; it starts with the
  pseudo-random values described in ram.v.
- Opcodes that are not required (0x0B-0x0F, 0x13-0x16) and empty ROM
  locations (all 0s) execute as no operation.
