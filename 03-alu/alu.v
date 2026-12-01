/*

Name: Nicholas Soliz
Assignment: Project 3

*/

// ============================================================================
// File    : alu.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : November 2026
// Purpose : 32-bit arithmetic logic unit (ALU / function unit) with Z, N, C
//           and V condition code bits.
//
// Ports
//   clk     - clock; the condition code bits update on its rising edge
//   rst     - synchronous active-high reset; clears Z, N, C and V to 0
//   opcode  - 5-bit operation select (see the opcode table below)
//   busA    - 32-bit operand A (also the pass-through bus for LD)
//   busB    - 32-bit operand B (the shift amount for SL and SR)
//   result  - 32-bit result of the selected operation
//   Z N C V - condition code bits: zero, negative, carry, overflow
//
// Opcodes (5 bits)                         Flags affected (appendix)
//   0x01 LD   result = busA                 none
//   0x03 ADD  result = busA + busB          N V C Z
//   0x04 SUB  result = busA - busB          N V C Z
//   0x05 AND  result = busA & busB          Z
//   0x06 OR   result = busA | busB          Z
//   0x07 XOR  result = busA ^ busB          Z
//   0x08 NOT  result = ~busA                Z
//   0x09 SL   result = busA << busB         C Z
//   0x0A SR   result = busA >> busB         Z
//   other     result = 0                    none
//
// Timing
//   - result is combinational: it follows opcode, busA and busB right away,
//     like the function unit in the Lesson 6 datapath.
//   - Z, N, C and V are a 4-bit status register. On every rising clock edge,
//     each flag the current operation affects is loaded with its new value;
//     each flag it does not affect keeps its old value. So the flags shown
//     during a clock cycle belong to the operation of the previous edge.
//
// Flag definitions (Lesson 6, slides 7-9)
//   N = MSB of the result.
//   Z = 1 when all 32 result bits are 0.
//   C, ADD = carry out of bit 31.
//   C, SUB = carry out of busA + ~busB + 1 (subtraction is addition of the
//            two's complement, Lesson 6 slide 8). C = 1 means no borrow
//            (busA >= busB as unsigned numbers); C = 0 means a borrow.
//   C, SL  = the last bit shifted out of bit 31. A shift by 0 shifts nothing
//            out, so C = 0; for a shift of 32, C = busA[0]; for a shift of
//            more than 32, C = 0.
//   V, ADD = both operands have the same sign and the result has the other
//            sign (pos + pos = neg, or neg + neg = pos).
//   V, SUB = the operands have different signs and the result's sign differs
//            from busA (pos - neg = neg, or neg - pos = pos).
//
// Shifts
//   SL and SR are logical shifts (0s shift in), by the full 32-bit value on
//   busB. A shift by 32 or more gives a result of 0.
// ============================================================================
// Include guard: alu_tb.v pulls this file in with `include "alu.v".
// The guard lets the testbench be compiled by itself or together with
// alu.v without defining the module twice.
`ifndef ALU_V
`define ALU_V

`timescale 1ns/1ps
`default_nettype none

module alu (
    input  wire        clk,
    input  wire        rst,
    input  wire [4:0]  opcode,
    input  wire [31:0] busA,
    input  wire [31:0] busB,
    output reg  [31:0] result,
    output reg         Z,
    output reg         N,
    output reg         C,
    output reg         V
);
    // ------------------------------------------------------------------
    // Opcodes
    // ------------------------------------------------------------------
    localparam [4:0] OP_LD  = 5'h01,
                     OP_ADD = 5'h03,
                     OP_SUB = 5'h04,
                     OP_AND = 5'h05,
                     OP_OR  = 5'h06,
                     OP_XOR = 5'h07,
                     OP_NOT = 5'h08,
                     OP_SL  = 5'h09,
                     OP_SR  = 5'h0A;

    // ------------------------------------------------------------------
    // Arithmetic: one 33-bit adder per operation; bit 32 is the carry out.
    // SUB uses busA + ~busB + 1 (two's complement), as in Lesson 6.
    // ------------------------------------------------------------------
    wire [32:0] addSum  = {1'b0, busA} + {1'b0, busB};
    wire [32:0] subDiff = {1'b0, busA} + {1'b0, ~busB} + 33'd1;

    // Overflow from the operand and result signs.
    wire addV = (busA[31] == busB[31]) && (addSum[31]  != busA[31]);
    wire subV = (busA[31] != busB[31]) && (subDiff[31] != busA[31]);

    // ------------------------------------------------------------------
    // Shifts: shifting the 33-bit value {0, busA} left leaves the last bit
    // shifted out of bit 31 in bit 32. Verilog gives 0 for any shift amount
    // of 33 or more, which matches the C definition above.
    // ------------------------------------------------------------------
    wire [32:0] slWide  = {1'b0, busA} << busB;
    wire [31:0] srValue = busA >> busB;      // 0 for busB >= 32

    // ------------------------------------------------------------------
    // Result multiplexer and next-flag logic (combinational).
    // upd* = 1 when the operation affects that flag (appendix table).
    // ------------------------------------------------------------------
    reg  nextC, nextV;
    reg  updZ, updN, updC, updV;

    always @(*) begin
        // Defaults: result 0, no flag affected.
        result = 32'd0;
        nextC  = 1'b0;
        nextV  = 1'b0;
        updZ   = 1'b0;
        updN   = 1'b0;
        updC   = 1'b0;
        updV   = 1'b0;

        case (opcode)
            OP_LD: begin
                result = busA;                   // pass-through, no flags
            end
            OP_ADD: begin
                result = addSum[31:0];
                nextC  = addSum[32];
                nextV  = addV;
                {updZ, updN, updC, updV} = 4'b1111;
            end
            OP_SUB: begin
                result = subDiff[31:0];
                nextC  = subDiff[32];            // 1 = no borrow
                nextV  = subV;
                {updZ, updN, updC, updV} = 4'b1111;
            end
            OP_AND: begin
                result = busA & busB;
                updZ   = 1'b1;
            end
            OP_OR: begin
                result = busA | busB;
                updZ   = 1'b1;
            end
            OP_XOR: begin
                result = busA ^ busB;
                updZ   = 1'b1;
            end
            OP_NOT: begin
                result = ~busA;
                updZ   = 1'b1;
            end
            OP_SL: begin
                result = slWide[31:0];
                nextC  = slWide[32];             // last bit shifted out
                updZ   = 1'b1;
                updC   = 1'b1;
            end
            OP_SR: begin
                result = srValue;
                updZ   = 1'b1;
            end
            default: begin
                result = 32'd0;                  // unused opcode: no operation
            end
        endcase
    end

    wire nextZ = (result == 32'd0);
    wire nextN = result[31];

    // ------------------------------------------------------------------
    // Status register: affected flags load, the others hold.
    // ------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            Z <= 1'b0;
            N <= 1'b0;
            C <= 1'b0;
            V <= 1'b0;
        end else begin
            if (updZ) Z <= nextZ;
            if (updN) N <= nextN;
            if (updC) C <= nextC;
            if (updV) V <= nextV;
        end
    end

endmodule

`default_nettype wire

`endif // ALU_V
