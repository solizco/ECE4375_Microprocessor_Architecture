/*

Name: Nicholas Soliz
Assignment: Project 4

*/

// ============================================================================
// File    : rom_tb.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : November 2026
// Purpose : Self-checking testbench for rom (32 x 4 ROM).
//
// Run (Icarus Verilog, from this folder):
//   iverilog -o rom.vvp rom_tb.v
//   vvp rom.vvp
// rom_tb.v includes rom.v (below), so only the testbench file needs to be
// compiled. Compiling both files also works because rom.v has an include
// guard. Waveforms are written to rom.vcd.
//
// How it checks
//   The testbench holds its own list of the 32 values the ROM should
//   contain (array `expected`, written out one address at a time), and
//   compares the data bus with it. Comparisons use !== so an unknown (x)
//   or high-impedance (z) value counts as a failure.
//
// Tests
//   T1  Before reset the ROM is unprogrammed: a selected read gives x.
//   T2  Reset loads the contents: all 32 addresses read the stored data
//       with CS = 0 (printed table).
//   T3  CS = 1 (inactive): data reads 0 at all 32 addresses.
//   T4  CS toggling at every address: CS = 0 shows the data, CS = 1 shows 0.
//   T5  Reset pulsed again while reading: contents are unchanged and still
//       correct at all 32 addresses; output is 0 during reset with CS = 1.
// ============================================================================

// Pull in the ROM design so this testbench compiles on its own.
`include "rom.v"

`timescale 1ns/1ps

module rom_tb;

    // ------------------------------------------------------------------
    // DUT signals
    // ------------------------------------------------------------------
    localparam integer DEPTH = 32;

    reg        CS_n  = 1'b1;      // start deselected
    reg        reset = 1'b0;
    reg  [4:0] addr  = 5'd0;
    wire [3:0] data;

    rom dut (.CS_n(CS_n), .reset(reset), .addr(addr), .data(data));

    // ------------------------------------------------------------------
    // Expected contents (same random values documented in rom.v)
    // ------------------------------------------------------------------
    reg [3:0] expected [0:DEPTH-1];
    initial begin
        expected[0]  = 4'hA; expected[1]  = 4'hD; expected[2]  = 4'hA; expected[3]  = 4'h8;
        expected[4]  = 4'hC; expected[5]  = 4'h3; expected[6]  = 4'hD; expected[7]  = 4'h6;
        expected[8]  = 4'hD; expected[9]  = 4'h9; expected[10] = 4'h0; expected[11] = 4'h2;
        expected[12] = 4'h1; expected[13] = 4'h2; expected[14] = 4'h4; expected[15] = 4'h5;
        expected[16] = 4'h7; expected[17] = 4'hD; expected[18] = 4'h9; expected[19] = 4'h8;
        expected[20] = 4'h0; expected[21] = 4'h4; expected[22] = 4'h3; expected[23] = 4'h0;
        expected[24] = 4'h7; expected[25] = 4'h8; expected[26] = 4'h4; expected[27] = 4'h0;
        expected[28] = 4'h9; expected[29] = 4'hE; expected[30] = 4'hA; expected[31] = 4'h6;
    end

    // ------------------------------------------------------------------
    // Counters and helpers
    // ------------------------------------------------------------------
    integer checks = 0, errors = 0, testErrors = 0;
    integer testsPassed = 0, testsFailed = 0;
    integer a;

    task begin_test(input [8*80-1:0] title);
        begin
            $display("%0s", title);
            testErrors = 0;
        end
    endtask

    task end_test;
        begin
            if (testErrors == 0) begin
                $display("    PASS  (%0d checks so far)", checks);
                testsPassed = testsPassed + 1;
            end else begin
                $display("    FAIL  (%0d errors)", testErrors);
                testsFailed = testsFailed + 1;
            end
        end
    endtask

    // Compare the data bus with the value it should have.
    task check(input [3:0] want);
        begin
            checks = checks + 1;
            if (data !== want) begin
                errors = errors + 1;
                testErrors = testErrors + 1;
                if (testErrors <= 10)
                    $display("    ERROR @%0t: CS_n=%b reset=%b addr=%0d data=%b, expected %b",
                             $time, CS_n, reset, addr, data, want);
            end
        end
    endtask

    // Set CS and the address, wait for the output to settle, and check it.
    task read_check(input cs, input [4:0] address, input [3:0] want);
        begin
            CS_n = cs;
            addr = address;
            #5;
            check(want);
        end
    endtask

    // Pulse reset high for 10 ns.
    task pulse_reset;
        begin
            reset = 1'b1;
            #10;
            reset = 1'b0;
            #5;
        end
    endtask

    // ------------------------------------------------------------------
    // Test sequence
    // ------------------------------------------------------------------
    initial begin
        $dumpfile("rom.vcd");
        $dumpvars(0, rom_tb);

        $display("==============================================================");
        $display(" ECE4375 Project 4 - 32 x 4 ROM testbench");
        $display(" CS_n is active low; reset is active high");
        $display("==============================================================");
        #5;

        // T1 ----------------------------------------------------------
        begin_test("T1  before reset the ROM is unprogrammed: selected reads are x");
        for (a = 0; a < DEPTH; a = a + 1)
            read_check(1'b0, a, 4'bxxxx);
        $display("    e.g. addr 0 before reset: data = %b", data);
        end_test;

        // T2 ----------------------------------------------------------
        begin_test("T2  reset loads the contents; read all 32 addresses with CS = 0");
        CS_n = 1'b1;
        pulse_reset;
        $display("    addr  data  expected");
        for (a = 0; a < DEPTH; a = a + 1) begin
            read_check(1'b0, a, expected[a]);
            $display("     %2d    %h     %h      %0s", a, data, expected[a],
                     (data === expected[a]) ? "OK" : "MISMATCH");
        end
        end_test;

        // T3 ----------------------------------------------------------
        begin_test("T3  CS = 1 (inactive): data reads 0 at all 32 addresses");
        for (a = 0; a < DEPTH; a = a + 1)
            read_check(1'b1, a, 4'h0);
        CS_n = 1'b1; addr = 5'd1; #5;
        $display("    e.g. addr 1 (stores %h) with CS = 1: data = %h", expected[1], data);
        end_test;

        // T4 ----------------------------------------------------------
        begin_test("T4  CS toggled at every address: CS = 0 -> data, CS = 1 -> 0");
        for (a = 0; a < DEPTH; a = a + 1) begin
            read_check(1'b0, a, expected[a]);
            read_check(1'b1, a, 4'h0);
            read_check(1'b0, a, expected[a]);
        end
        end_test;

        // T5 ----------------------------------------------------------
        begin_test("T5  reset again: output 0 during reset with CS = 1; contents unchanged");
        CS_n = 1'b1;
        reset = 1'b1;
        #5;
        check(4'h0);                       // deselected during reset -> 0
        #5;
        reset = 1'b0;
        #5;
        for (a = 0; a < DEPTH; a = a + 1)
            read_check(1'b0, a, expected[a]);
        end_test;

        // Summary -----------------------------------------------------
        $display("==============================================================");
        if (errors == 0)
            $display(" ALL %0d TESTS PASSED (%0d checks, 0 errors)", testsPassed, checks);
        else
            $display(" FAILED: %0d of %0d tests failed (%0d of %0d checks failed)",
                     testsFailed, testsPassed + testsFailed, errors, checks);
        $display("==============================================================");
        $finish;
    end

endmodule
