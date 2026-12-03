/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : rom.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026 (Project 4 ROM, resized to 64 x 49)
// Purpose : Program memory: 64 locations x 49 bits (one instruction each).
//
// Ports (same names as the Project 4 ROM)
//   CS_n   - chip select, ACTIVE LOW. 0 = ROM selected, 1 = not selected
//   reset  - active-high reset. A rising edge reloads the program into DATA
//   addr   - 6-bit address bus (locations 0-63), driven by the CPU's PC
//   data   - 49-bit instruction output bus
//
// Behavior
//   - CS_n = 0: data = DATA[addr]. The output is a continuous assignment,
//     so it follows addr right away (asynchronous read).
//   - CS_n = 1: data = 0 (opcode 0 = no operation).
//   - The program is loaded at power-on (time 0) and again on every rising
//     edge of reset: every location is cleared to 0 (no operation), then
//     the program lines below are written. Loading at power-on means the
//     ROM is never empty, even if a testbench holds reset high from time 0
//     (which produces no rising edge).
//
// LOADING A PROGRAM
//   The course assembler (crASM) prints one line per instruction:
//       DATA[]=49'h1001ABCDEF12;
//   Number the lines DATA[0], DATA[1], ... and paste them between the
//   PROGRAM START and PROGRAM END markers below, replacing the default
//   program. Nothing else needs to change.
// ============================================================================

// Include guard: cpu_tb.v pulls this file in with `include "rom.v". The guard
// keeps the module from being defined twice.
`ifndef ROM_V
`define ROM_V

`include "defines.v"

`timescale 1ns/1ps
`default_nettype none

module rom (
    input  wire                     CS_n,
    input  wire                     reset,
    input  wire [`ROM_ADDR_W-1:0]   addr,
    output wire [`INSTR_W-1:0]      data
);
    localparam [`INSTR_W-1:0] NOP_WORD = {`INSTR_W{1'b0}};

    reg [`INSTR_W-1:0] DATA [0:`ROM_DEPTH-1];      // program memory array
    integer i;

    // ------------------------------------------------------------------
    // Load the program at power-on and on every rising edge of reset.
    // ------------------------------------------------------------------
    initial load_program;
    always @(posedge reset) load_program;

    // Clear the ROM, then write the program. Blocking assignments (=) are
    // used so the clear loop finishes before the program lines are written.
    task load_program;
    begin
        for (i = 0; i < `ROM_DEPTH; i = i + 1)
            DATA[i] = NOP_WORD;

        // ======================= PROGRAM START ==========================
        // Default program: every instruction and addressing mode, data
        // hazards, a loop and all three branches (source and expected
        // results are in programs/main.asm).
        DATA[0]=49'h10010000000A;    // ld r1, #$0000000A
        DATA[1]=49'h100200000003;    // ld r2, #3
        DATA[2]=49'h382300000002;    // add r3, r1, r2
        DATA[3]=49'h3064000000FF;    // add r4, r3, #$FF
        DATA[4]=49'h488500000001;    // sub r5, r4, r1
        DATA[5]=49'h40A600000002;    // sub r6, r5, #2
        DATA[6]=49'h58C700000004;    // and r7, r6, r4
        DATA[7]=49'h50880000000F;    // and r8, r4, #$0F
        DATA[8]=49'h690900000001;    // or r9, r8, r1
        DATA[9]=49'h612A000000F0;    // or r10, r9, #$F0
        DATA[10]=49'h794B00000009;   // xor r11, r10, r9
        DATA[11]=49'h716C000000FF;   // xor r12, r11, #$FF
        DATA[12]=49'h898D00000000;   // not r13, r12
        DATA[13]=49'h902E00000004;   // sl r14, r1, #4
        DATA[14]=49'h982F00000002;   // sl r15, r1, r2
        DATA[15]=49'hA1D000000002;   // sr r16, r14, #2
        DATA[16]=49'hA9D100000002;   // sr r17, r14, r2
        DATA[17]=49'h260000000010;   // st r16, $10
        DATA[18]=49'h141200000010;   // ld r18, $10
        DATA[19]=49'h3A5300000012;   // add r19, r18, r18
        DATA[20]=49'h1A7400000000;   // ld r20, r19
        DATA[21]=49'h101500000005;   // ld r21, #5
        DATA[22]=49'h101600000000;   // ld r22, #0
        DATA[23]=49'h3AD600000015;   // add r22, r22, r21
        DATA[24]=49'h42B500000001;   // sub r21, r21, #1
        DATA[25]=49'h1100000000017;  // bnz #loop
        DATA[26]=49'h26C000000011;   // st r22, $11
        DATA[27]=49'h42D70000000F;   // sub r23, r22, #15
        DATA[28]=49'h101800001234;   // ld r24, #$1234
        DATA[29]=49'h100000000001F;  // bz #skip1
        DATA[30]=49'h101900000BAD;   // ld r25, #$BAD
        DATA[31]=49'h10190000600D;   // ld r25, #$600D
        DATA[32]=49'h303A00000000;   // add r26, r1, #0
        DATA[33]=49'h100000000002B;  // bz #bad
        DATA[34]=49'h1200000000025;  // bra #skip2
        DATA[35]=49'h101B00000BAD;   // ld r27, #$BAD
        DATA[36]=49'h101B00000BAD;   // ld r27, #$BAD
        DATA[37]=49'h101C00000028;   // ld r28, #done
        DATA[38]=49'h12B8000000000;  // bra r28
        DATA[39]=49'h101D00000BAD;   // ld r29, #$BAD
        DATA[40]=49'h101D00000D0E;   // ld r29, #$D0E
        DATA[41]=49'h33A000000001;   // add r0, r29, #1
        DATA[42]=49'h120000000002A;  // bra #end
        DATA[43]=49'h101E00000BAD;   // ld r30, #$BAD
        DATA[44]=49'h120000000002B;  // bra #bad
        // ======================== PROGRAM END ===========================
    end
    endtask

    // ------------------------------------------------------------------
    // Read: selected -> stored instruction; not selected -> 0 (NOP).
    // ------------------------------------------------------------------
    assign data = (CS_n == 1'b0) ? DATA[addr] : NOP_WORD;

endmodule

`default_nettype wire

`endif // ROM_V
