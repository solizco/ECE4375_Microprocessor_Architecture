/*

Name: Nicholas Soliz
Assignment: Project 4

*/

// ============================================================================
// File    : rom.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : November 2026
// Purpose : 32 x 4 read-only memory (ROM): 32 locations, 4 bits each.
//
// Ports
//   CS_n   - chip select, ACTIVE LOW. 0 = ROM selected, 1 = not selected
//   reset  - active-high reset. A rising edge loads (initializes) all 32
//            memory locations with the ROM's stored contents
//   addr   - 5-bit address bus (locations 0-31)
//   data   - 4-bit data output bus
//
// Behavior
//   - CS_n = 0: data = contents of location addr. The output is
//     combinational, so it follows addr right away.
//   - CS_n = 1: data = 0, whatever the address is.
//   - reset: the memory array is loaded from ROM_CONTENTS. Until the first
//     reset the array is unprogrammed, so a selected ROM reads x (unknown)
//     before reset; the testbench shows this to prove reset loads the data.
//
// Contents
//   ROM_CONTENTS holds 32 randomly generated 4-bit values (generated once,
//   then fixed, so the testbench can check every location). Location i is
//   bits [4*i+3 : 4*i], so the rightmost hex digit is location 0:
//     addr : 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15
//     data : A D A 8 C 3 D 6 D 9  0  2  1  2  4  5
//     addr :16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31
//     data : 7  D  9  8  0  4  3  0  7  8  4  0  9  E  A  6
// ============================================================================

// Include guard: rom_tb.v pulls this file in with `include "rom.v". The guard
// lets the testbench be compiled by itself or together with rom.v without
// defining the module twice.
`ifndef ROM_V
`define ROM_V

`timescale 1ns/1ps
`default_nettype none

module rom (
    input  wire       CS_n,
    input  wire       reset,
    input  wire [4:0] addr,
    output wire [3:0] data
);
    localparam integer   DEPTH = 32;              // number of locations
    localparam [3:0]     ZERO  = 4'h0;

    // Randomly generated contents, location 31 (left) ... location 0 (right).
    localparam [4*DEPTH-1:0] ROM_CONTENTS = 128'h6AE90487_034089D7_5421209D_6D3C8ADA;

    reg [3:0] mem [0:DEPTH-1];                    // memory array
    integer i;

    // ------------------------------------------------------------------
    // Reset: initialize every location from ROM_CONTENTS.
    // ------------------------------------------------------------------
    always @(posedge reset) begin
        for (i = 0; i < DEPTH; i = i + 1)
            mem[i] <= ROM_CONTENTS[4*i +: 4];
    end

    // ------------------------------------------------------------------
    // Read: selected -> stored data; not selected -> 0.
    // ------------------------------------------------------------------
    assign data = (CS_n == 1'b0) ? mem[addr] : ZERO;

endmodule

`default_nettype wire

`endif // ROM_V
