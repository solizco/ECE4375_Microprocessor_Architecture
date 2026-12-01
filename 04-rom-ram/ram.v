/*

Name: Nicholas Soliz
Assignment: Project 4

*/

// ============================================================================
// File    : ram.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : November 2026
// Purpose : 32 x 4 random access memory (RAM): 32 locations, 4 bits each,
//           with one bidirectional (inout) data bus.
//
// Ports
//   CS_n  - chip select,   ACTIVE LOW. 0 = RAM selected
//   OE_n  - output enable, ACTIVE LOW. 0 = drive stored data onto the bus
//   WR_n  - write,         ACTIVE LOW. falling edge = write the bus data
//   addr  - 5-bit address bus (locations 0-31)
//   data  - 4-bit bidirectional data bus
//
// Behavior
//   Read : CS_n = 0, OE_n = 0, WR_n = 1 -> the RAM drives data = mem[addr].
//   Write: on the FALLING edge of WR_n, while CS_n = 0, the value on the data
//          bus is latched into mem[addr]. Changes to the bus after that edge
//          (while WR_n stays low) are not stored.
//   High impedance (z): in every other case the RAM does not drive the bus:
//     - CS_n = 1: always z, whatever OE_n and WR_n do
//     - OE_n = 1: z
//     - WR_n = 0: z. During a write the bus carries data INTO the RAM, so
//       the RAM must not drive it at the same time (no bus contention), even
//       if OE_n is also low.
//
// Initial contents
//   The RAM starts with 32 randomly generated 4-bit values (generated once,
//   then fixed, so the testbench can check every location). Location i is
//   bits [4*i+3 : 4*i], so the rightmost hex digit is location 0:
//     addr : 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15
//     data : B B D 4 6 A C A 1 C  0  1  2  9  1  5
//     addr :16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31
//     data : 1  4  B  B  E  F  E  F  5  1  8  C  9  D  3  8
// ============================================================================

// Include guard: ram_tb.v pulls this file in with `include "ram.v". The guard
// lets the testbench be compiled by itself or together with ram.v without
// defining the module twice.
`ifndef RAM_V
`define RAM_V

`timescale 1ns/1ps
`default_nettype none

module ram (
    input  wire       CS_n,
    input  wire       OE_n,
    input  wire       WR_n,
    input  wire [4:0] addr,
    inout  wire [3:0] data
);
    localparam integer   DEPTH  = 32;             // number of locations
    localparam [3:0]     HIGH_Z = 4'bzzzz;

    // Randomly generated initial contents, location 31 (left) ... 0 (right).
    localparam [4*DEPTH-1:0] INIT_CONTENTS = 128'h83D9C815_FEFEBB41_519210C1_ACA64DBB;

    reg [3:0] mem [0:DEPTH-1];                    // memory array
    integer i;

    // ------------------------------------------------------------------
    // Initial contents (randomized values above).
    // ------------------------------------------------------------------
    initial begin
        for (i = 0; i < DEPTH; i = i + 1)
            mem[i] = INIT_CONTENTS[4*i +: 4];
    end

    // ------------------------------------------------------------------
    // Write: latch the bus into the selected location on the falling edge
    // of WR_n, only when the chip is selected.
    // ------------------------------------------------------------------
    always @(negedge WR_n) begin
        if (CS_n == 1'b0)
            mem[addr] <= data;
    end

    // ------------------------------------------------------------------
    // Read / tristate: drive the bus only for a read (CS_n = 0, OE_n = 0,
    // WR_n = 1); otherwise release it (high impedance).
    // ------------------------------------------------------------------
    wire readEnable = (CS_n == 1'b0) && (OE_n == 1'b0) && (WR_n == 1'b1);

    assign data = readEnable ? mem[addr] : HIGH_Z;

endmodule

`default_nettype wire

`endif // RAM_V
