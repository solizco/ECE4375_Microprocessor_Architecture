/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : ram.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026 (Project 4 RAM, resized to 128 x 32)
// Purpose : Data memory: 128 locations x 32 bits, with one bidirectional
//           (inout) 32-bit data bus (undergraduate version: one word per
//           access).
//
// Ports (same names as the Project 4 RAM)
//   CS_n  - chip select,   ACTIVE LOW. 0 = RAM selected
//   OE_n  - output enable, ACTIVE LOW. 0 = drive stored data onto the bus
//   WR_n  - write,         ACTIVE LOW. falling edge = write the bus data
//   addr  - 7-bit address bus (locations 0-127)
//   data  - 32-bit bidirectional data bus
//
// Behavior (unchanged from Project 4)
//   Read : CS_n = 0, OE_n = 0, WR_n = 1 -> the RAM drives data = mem[addr].
//   Write: on the FALLING edge of WR_n, while CS_n = 0, the value on the data
//          bus is latched into mem[addr].
//   High impedance (z) in every other case: CS_n = 1, OE_n = 1, or WR_n = 0
//   (during a write the bus carries data into the RAM, so the RAM never
//   drives it at the same time).
//
// Initial contents
//   Every location starts with a pseudo-random 32-bit value:
//       mem[i] = (i + 1) * 32'h9E3779B9      (keep the low 32 bits)
//   The multiplier is the 32-bit "golden ratio" constant, which scrambles
//   the bits so consecutive locations look random, while the values stay
//   fixed from run to run so the testbench can check them.
//   Examples: mem[0] = 9E3779B9, mem[1] = 3C6EF372, mem[2] = DAA66D2B
// ============================================================================

// Include guard: cpu_tb.v pulls this file in with `include "ram.v". The guard
// keeps the module from being defined twice.
`ifndef RAM_V
`define RAM_V

`include "defines.v"

`timescale 1ns/1ps
`default_nettype none

module ram (
    input  wire                     CS_n,
    input  wire                     OE_n,
    input  wire                     WR_n,
    input  wire [`RAM_ADDR_W-1:0]   addr,
    inout  wire [`WORD_W-1:0]       data
);
    localparam [`WORD_W-1:0] HIGH_Z    = {`WORD_W{1'bz}};
    localparam [`WORD_W-1:0] SCRAMBLER = 32'h9E3779B9;

    reg [`WORD_W-1:0] mem [0:`RAM_DEPTH-1];        // memory array
    integer i;

    // ------------------------------------------------------------------
    // Initial contents (pseudo-random, see header).
    // ------------------------------------------------------------------
    initial begin
        for (i = 0; i < `RAM_DEPTH; i = i + 1)
            mem[i] = (i + 1) * SCRAMBLER;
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
