/*

Name: Nicholas Soliz
Assignment: Project 4

*/

// ============================================================================
// File    : ram_tb.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : November 2026
// Purpose : Self-checking testbench for ram (32 x 4 RAM, bidirectional bus).
//
// Run (Icarus Verilog, from this folder):
//   iverilog -o ram.vvp ram_tb.v
//   vvp ram.vvp
// ram_tb.v includes ram.v (below), so only the testbench file needs to be
// compiled. Compiling both files also works because ram.v has an include
// guard. Waveforms are written to ram.vcd.
//
// How it checks
//   The testbench keeps its own copy of what every location should hold
//   (array `expected`). The data bus is shared: the testbench drives it only
//   while writing (tbDriveEn = 1) and releases it (z) the rest of the time,
//   so during reads and tristate checks the only possible driver is the
//   RAM. Comparisons use !== so x and z are told apart from real data.
//
// Tests
//   T1  Initial (random) contents: read all 32 addresses (printed table).
//   T2  CS = 1: the bus is z at all 32 addresses for every OE/WR
//       combination, and a WR falling edge writes nothing.
//   T3  OE: with CS = 0 and WR = 1, OE = 0 drives the stored data and
//       OE = 1 gives z, at all 32 addresses.
//   T4  Write all 32 addresses, read all back (printed table). The data for
//       address k is chosen so that two addresses that differ in one address
//       bit never hold the same value, so a write to the wrong address is
//       caught.
//   T5  Write the complement of T4's data to all 32 (every bit 0 and 1).
//   T6  Write is latched on the FALLING edge of WR: the bus value at the
//       falling edge is stored; changing the bus while WR is low, or just
//       before WR rises, does not change the stored value (all 32).
//   T7  WR low: the RAM never drives the bus while WR is low, even with
//       OE = 0. (a) Nobody else driving: the bus stays z. (b) During a
//       write, OE is pulled low while WR is still low: the bus keeps the
//       testbench's value (no x from two drivers), the value is stored, and
//       it is read back once WR returns high.
// ============================================================================

// Pull in the RAM design so this testbench compiles on its own.
`include "ram.v"

`timescale 1ns/1ps

module ram_tb;

    // ------------------------------------------------------------------
    // DUT signals
    // ------------------------------------------------------------------
    localparam integer DEPTH = 32;

    reg        CS_n = 1'b1;          // all control inputs start inactive (high)
    reg        OE_n = 1'b1;
    reg        WR_n = 1'b1;
    reg  [4:0] addr = 5'd0;
    wire [3:0] data;                 // shared bidirectional bus

    reg  [3:0] tbDrive   = 4'h0;     // value the testbench puts on the bus
    reg        tbDriveEn = 1'b0;     // 1 = testbench drives the bus
    assign data = tbDriveEn ? tbDrive : 4'bzzzz;

    ram dut (.CS_n(CS_n), .OE_n(OE_n), .WR_n(WR_n), .addr(addr), .data(data));

    // ------------------------------------------------------------------
    // Expected contents. Starts as the random values documented in ram.v
    // and is updated by every write the RAM should accept.
    // ------------------------------------------------------------------
    reg [3:0] expected [0:DEPTH-1];
    initial begin
        expected[0]  = 4'hB; expected[1]  = 4'hB; expected[2]  = 4'hD; expected[3]  = 4'h4;
        expected[4]  = 4'h6; expected[5]  = 4'hA; expected[6]  = 4'hC; expected[7]  = 4'hA;
        expected[8]  = 4'h1; expected[9]  = 4'hC; expected[10] = 4'h0; expected[11] = 4'h1;
        expected[12] = 4'h2; expected[13] = 4'h9; expected[14] = 4'h1; expected[15] = 4'h5;
        expected[16] = 4'h1; expected[17] = 4'h4; expected[18] = 4'hB; expected[19] = 4'hB;
        expected[20] = 4'hE; expected[21] = 4'hF; expected[22] = 4'hE; expected[23] = 4'hF;
        expected[24] = 4'h5; expected[25] = 4'h1; expected[26] = 4'h8; expected[27] = 4'hC;
        expected[28] = 4'h9; expected[29] = 4'hD; expected[30] = 4'h3; expected[31] = 4'h8;
    end

    // ------------------------------------------------------------------
    // Counters and helpers
    // ------------------------------------------------------------------
    integer checks = 0, errors = 0, testErrors = 0;
    integer testsPassed = 0, testsFailed = 0;
    integer a, cs, oe, wr;

    // Data pattern for T4: address bits [3:0], inverted when address bit 4
    // is 1. Any two addresses one bit apart get different values.
    function [3:0] pattern(input integer k);
        reg [4:0] kk;
        begin
            kk = k;
            pattern = kk[3:0] ^ {4{kk[4]}};
        end
    endfunction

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
                    $display("    ERROR @%0t: CS_n=%b OE_n=%b WR_n=%b addr=%0d data=%b, expected %b",
                             $time, CS_n, OE_n, WR_n, addr, data, want);
            end
        end
    endtask

    // Return all controls to inactive and release the bus.
    task idle;
        begin
            CS_n = 1'b1; OE_n = 1'b1; WR_n = 1'b1;
            tbDriveEn = 1'b0;
            #5;
        end
    endtask

    // Read one address (CS = 0, OE = 0, WR = 1) and check it.
    task read_check(input [4:0] address);
        begin
            tbDriveEn = 1'b0;
            addr = address;
            CS_n = 1'b0; OE_n = 1'b0; WR_n = 1'b1;
            #5;
            check(expected[address]);
            idle;
        end
    endtask

    task read_all;
        integer r;
        begin
            for (r = 0; r < DEPTH; r = r + 1)
                read_check(r);
        end
    endtask

    // Normal write: put the value on the bus, select the chip, then a
    // falling edge on WR stores it. The bus is held through the WR pulse.
    task write(input [4:0] address, input [3:0] value);
        begin
            addr = address;
            tbDrive = value; tbDriveEn = 1'b1;
            CS_n = 1'b0; OE_n = 1'b1;
            #5  WR_n = 1'b0;                    // falling edge: data latched
            #5  WR_n = 1'b1;
            #5;
            expected[address] = value;
            idle;
        end
    endtask

    // ------------------------------------------------------------------
    // Test sequence
    // ------------------------------------------------------------------
    initial begin
        $dumpfile("ram.vcd");
        $dumpvars(0, ram_tb);

        $display("==============================================================");
        $display(" ECE4375 Project 4 - 32 x 4 RAM testbench");
        $display(" CS_n, OE_n and WR_n are all active low");
        $display("==============================================================");
        #5;

        // T1 ----------------------------------------------------------
        begin_test("T1  initial random contents: read all 32 addresses");
        $display("    addr  data  expected");
        for (a = 0; a < DEPTH; a = a + 1) begin
            tbDriveEn = 1'b0; addr = a;
            CS_n = 1'b0; OE_n = 1'b0; WR_n = 1'b1;
            #5;
            check(expected[a]);
            $display("     %2d    %h     %h      %0s", a, data, expected[a],
                     (data === expected[a]) ? "OK" : "MISMATCH");
            idle;
        end
        end_test;

        // T2 ----------------------------------------------------------
        begin_test("T2  CS = 1: bus is z for every OE/WR combination; WR edge writes nothing");
        CS_n = 1'b1; tbDriveEn = 1'b0;
        for (a = 0; a < DEPTH; a = a + 1) begin
            addr = a;
            for (oe = 0; oe < 2; oe = oe + 1)
                for (wr = 0; wr < 2; wr = wr + 1) begin
                    OE_n = oe; WR_n = wr;
                    #5;
                    check(4'bzzzz);
                end
            // Try to write while deselected: drive new data, WR falling edge.
            OE_n = 1'b1; WR_n = 1'b1;
            tbDrive = ~expected[a]; tbDriveEn = 1'b1;
            #5  WR_n = 1'b0;
            #5  WR_n = 1'b1;
            #5  tbDriveEn = 1'b0;
        end
        idle;
        $display("    e.g. CS_n=1, OE_n=0, WR_n=1: data = %b", data);
        read_all;                             // nothing was written
        end_test;

        // T3 ----------------------------------------------------------
        begin_test("T3  CS = 0, WR = 1: OE = 0 drives the data, OE = 1 gives z");
        for (a = 0; a < DEPTH; a = a + 1) begin
            tbDriveEn = 1'b0; addr = a;
            CS_n = 1'b0; WR_n = 1'b1;
            OE_n = 1'b0; #5; check(expected[a]);
            OE_n = 1'b1; #5; check(4'bzzzz);
            OE_n = 1'b0; #5; check(expected[a]);
            idle;
        end
        CS_n = 1'b0; WR_n = 1'b1; OE_n = 1'b1; addr = 5'd0; #5;
        $display("    e.g. addr 0 (stores %h) with OE_n=1: data = %b", expected[0], data);
        idle;
        end_test;

        // T4 ----------------------------------------------------------
        begin_test("T4  write all 32 addresses, then read all 32 back");
        for (a = 0; a < DEPTH; a = a + 1)
            write(a, pattern(a));
        $display("    addr  wrote  read");
        for (a = 0; a < DEPTH; a = a + 1) begin
            tbDriveEn = 1'b0; addr = a;
            CS_n = 1'b0; OE_n = 1'b0; WR_n = 1'b1;
            #5;
            check(expected[a]);
            $display("     %2d    %h      %h    %0s", a, expected[a], data,
                     (data === expected[a]) ? "OK" : "MISMATCH");
            idle;
        end
        end_test;

        // T5 ----------------------------------------------------------
        begin_test("T5  write the complement of T4's data to all 32 (every bit 0 and 1)");
        for (a = 0; a < DEPTH; a = a + 1)
            write(a, ~pattern(a));
        read_all;
        end_test;

        // T6 ----------------------------------------------------------
        begin_test("T6  data latched on the FALLING edge of WR (later bus changes ignored)");
        for (a = 0; a < DEPTH; a = a + 1) begin
            addr = a;
            CS_n = 1'b0; OE_n = 1'b1;
            tbDriveEn = 1'b1;
            tbDrive = 4'h0;                      // changes before the edge...
            #2  tbDrive = pattern(a);            // ...only this value is stored
            #3  WR_n = 1'b0;                     // falling edge
            #3  tbDrive = ~pattern(a);           // change while WR is low
            #3  tbDrive = 4'h5;                  // change again just before WR rises
            #2  WR_n = 1'b1;                     // rising edge: no write
            #3  tbDrive = 4'hA;                  // change after WR rises
            #2;
            expected[a] = pattern(a);
            idle;
        end
        read_all;
        end_test;

        // T7 ----------------------------------------------------------
        begin_test("T7  WR = 0: RAM never drives the bus, even with OE = 0");
        for (a = 0; a < DEPTH; a = a + 1) begin
            // (a) Nobody drives: WR taken low BEFORE selecting the chip (so
            //     there is no falling edge while selected and nothing is
            //     written), then CS = 0 and OE = 0: bus must stay z.
            addr = a; tbDriveEn = 1'b0;
            WR_n = 1'b0;
            #2  CS_n = 1'b0; OE_n = 1'b0;
            #5  check(4'bzzzz);
            idle;
            // (b) Normal write (OE = 1 when WR falls), then OE = 0 while WR
            //     is still low: the RAM must keep its output off, so the bus
            //     shows only the testbench's value (no x from two drivers).
            //     OE stays high until WR has fallen because before that the
            //     inputs CS = 0, OE = 0, WR = 1 are a read, and the RAM would
            //     correctly drive the bus.
            addr = a;
            tbDrive = pattern(a) ^ 4'h6; tbDriveEn = 1'b1;
            CS_n = 1'b0; OE_n = 1'b1;
            #5  WR_n = 1'b0;                     // falling edge: data latched
            #2  OE_n = 1'b0;                     // OE low during the write
            #3  check(pattern(a) ^ 4'h6);        // still only the testbench
            tbDriveEn = 1'b0;                    // testbench releases the bus
            #3  check(4'bzzzz);                  // RAM still not driving
            WR_n = 1'b1;                         // write ends: now a read
            #5;
            expected[a] = pattern(a) ^ 4'h6;
            check(expected[a]);                  // RAM drives the new value
            idle;
        end
        read_all;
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
