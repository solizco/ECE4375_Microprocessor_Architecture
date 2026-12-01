/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : registerFile.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026 (reused from Project 2, unchanged logic)
// Purpose : 32 x 32 register file (32 registers, each 32 bits wide).
//
// Ports
//   clk   - clock; all writes happen on its rising edge
//   rst   - synchronous active-high reset; clears every register to 0
//   RL    - register load: when 1, D is written into register DA at the
//           rising clock edge; when 0, no register changes
//   DA    - bus D address: which register (0-31) D is written into
//   D     - bus D: 32-bit input data bus
//   AA    - bus A address: which register drives busA
//   BA    - bus B address: which register drives busB
//   busA  - 32-bit output bus A = contents of register AA
//   busB  - 32-bit output bus B = contents of register BA
//
// Behavior
//   - Writes are one register at a time, through bus D, on the rising clock
//     edge when RL = 1 (synchronous write).
//   - Reads are combinational (asynchronous): busA and busB follow AA and BA
//     immediately, so both buses can read any two registers (or the same
//     register) in the same clock. A register that is being written shows its
//     old value until the clock edge and its new value right after it.
//   - All 32 registers (R0-R31) are general-purpose and loadable. They are
//     built from 32 x 32 = 1,024 flip-flops.
// ============================================================================
// Include guard: cpu.v pulls this file in with `include "registerFile.v".
// The guard keeps the module from being defined twice.
`ifndef REGISTERFILE_V
`define REGISTERFILE_V

`timescale 1ns/1ps
`default_nettype none

module registerFile (
    input  wire        clk,
    input  wire        rst,
    input  wire        RL,
    input  wire [4:0]  DA,
    input  wire [31:0] D,
    input  wire [4:0]  AA,
    input  wire [4:0]  BA,
    output wire [31:0] busA,
    output wire [31:0] busB
);
    localparam integer   NUM_REGS  = 32;          // registers 0-31
    localparam [31:0]    ZERO_WORD = 32'd0;

    // regOut[r] is the current contents of register r. Both read buses
    // select one of these 32 words.
    wire [31:0] regOut [0:NUM_REGS-1];

    // ------------------------------------------------------------------
    // Registers 0-31 and the write port (bus D).
    // Each register is a 32-bit flip-flop group with its own load enable.
    // The load enables are the outputs of a 5-to-32 decoder on DA, gated by
    // RL, so exactly one register can load per clock (one at a time).
    // The generate loop builds one copy per register; in a waveform viewer
    // they appear as g_reg[0].value ... g_reg[31].value.
    // ------------------------------------------------------------------
    genvar r;
    generate
        for (r = 0; r < NUM_REGS; r = r + 1) begin : g_reg
            localparam [4:0] ADDR = r;              // this register's number

            reg  [31:0] value;                      // stored contents
            wire        load = RL && (DA == ADDR);  // decoder output AND RL

            always @(posedge clk) begin
                if (rst)
                    value <= ZERO_WORD;             // synchronous reset
                else if (load)
                    value <= D;                     // write from bus D
            end

            assign regOut[r] = value;
        end
    endgenerate

    // ------------------------------------------------------------------
    // Read ports (bus A and bus B): combinational 32-to-1 multiplexers.
    // ------------------------------------------------------------------
    assign busA = regOut[AA];
    assign busB = regOut[BA];

endmodule

`default_nettype wire

`endif // REGISTERFILE_V
