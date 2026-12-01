/*
Name: Nicholas Soliz
Assignment: Project 2
*/

// ============================================================================
// File    : registerFile_tb.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : October 2026
// Purpose : Self-checking testbench for registerFile (32 x 32 register file).
//
// Run (Icarus Verilog, from this folder):
//   iverilog -o project2.vvp registerFile_tb.v registerFile.v
//   vvp project2.vvp
//
// The testbench keeps its own copy of what every register should hold
// (the "model", array `expected`). After every action it reads registers
// through busA and busB and compares them with the model. Comparisons use
// !== so an unknown (X) or floating (Z) bit also counts as a failure.
//
// Tests
//   T1  Reset: all 32 registers read 0 on busA and busB.
//   T2  Address decoding: write registers 0-31 one at a time; after each
//       write, read all 32 registers on both buses so a write that lands in
//       the wrong register (or in two registers) is caught.
//   T3  Read every register on busA and on busB (printed table).
//   T4  Two independent read ports: every (AA, BA) combination, 32 x 32.
//   T5  Every bit holds both 0 and 1: write the complement of the T2 data to
//       every register, R0 included, and read all of them back on both buses.
//   T6  RL = 0 blocks writes: drive D and DA for several clocks with RL low.
//   T7  Register 0 is a normal register: a write to R0 is stored and no
//       other register changes.
//   T8  Write timing: the register being written shows its old value before
//       the clock edge and the new value right after it (async read).
//   T9  Overwrite: the last value written to a register is the one kept.
//   T10 Reset clears registers that hold data.
//   T11 Reset wins over a load: rst and RL on the same rising edge with
//       DA = 9 leave R9 = 0.
// ============================================================================
`timescale 1ns/1ps

module registerFile_tb;

    // ------------------------------------------------------------------
    // Clock and DUT signals
    // ------------------------------------------------------------------
    localparam integer CLK_PERIOD = 10;   // 10 ns clock (100 MHz)
    localparam integer NUM_REGS   = 32;

    reg         clk = 1'b0;
    reg         rst = 1'b0;
    reg         RL  = 1'b0;
    reg  [4:0]  DA  = 5'd0;
    reg  [31:0] D   = 32'd0;
    reg  [4:0]  AA  = 5'd0;
    reg  [4:0]  BA  = 5'd0;
    wire [31:0] busA, busB;

    registerFile dut (
        .clk(clk), .rst(rst), .RL(RL), .DA(DA), .D(D),
        .AA(AA), .BA(BA), .busA(busA), .busB(busB)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ------------------------------------------------------------------
    // Model of the register contents and check counters
    // ------------------------------------------------------------------
    reg [31:0] expected [0:NUM_REGS-1];
    integer    checks = 0;          // total comparisons made
    integer    errors = 0;          // total comparisons that failed
    integer    testErrors;          // failures in the current test
    integer    testsPassed = 0, testsFailed = 0;
    integer    i, j, k;

    // Data pattern for register r: every register gets a different value, and
    // the register number appears in the value, so a misdirected write is
    // easy to spot in the printout. Example: register 5 -> 0xA505_5AFA.
    function [31:0] pattern(input integer r);
        pattern = {8'hA5, r[7:0], 8'h5A, ~r[7:0]};
    endfunction

    // ------------------------------------------------------------------
    // Helper tasks
    // ------------------------------------------------------------------

    // Start a test: print its title and clear its error count.
    task begin_test(input [8*96-1:0] title);
        begin
            $display("%0s", title);
            testErrors = 0;
        end
    endtask

    // Finish a test: print PASS or FAIL and the number of checks so far.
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

    // Compare one bus value with what is expected.
    task check(input [8*4-1:0] busName, input [4:0] addr,
               input [31:0] got, input [31:0] want);
        begin
            checks = checks + 1;
            if (got !== want) begin
                errors     = errors + 1;
                testErrors = testErrors + 1;
                if (testErrors <= 10)   // limit the printout per test
                    $display("    ERROR @%0t: %0s reading R%0d = %h, expected %h",
                             $time, busName, addr, got, want);
            end
        end
    endtask

    // Point busA at register ra and busB at register rb, wait for the
    // combinational read, and check both buses against the model.
    task read_check(input [4:0] ra, input [4:0] rb);
        begin
            AA = ra;
            BA = rb;
            #1;
            check("busA", ra, busA, expected[ra]);
            check("busB", rb, busB, expected[rb]);
        end
    endtask

    // Read all 32 registers on busA and on busB (busB in the reverse order,
    // so the two buses are reading different registers at the same time).
    task read_all;
        integer r;
        begin
            for (r = 0; r < NUM_REGS; r = r + 1)
                read_check(r, NUM_REGS - 1 - r);
        end
    endtask

    // Write `value` into register `addr` through bus D: set D, DA and RL
    // after a falling edge, let the rising edge load it, then drop RL.
    // The model is updated the same way the hardware should behave.
    task write_reg(input [4:0] addr, input [31:0] value);
        begin
            @(negedge clk);
            DA = addr;
            D  = value;
            RL = 1'b1;
            @(posedge clk);
            #1;
            expected[addr] = value;
            @(negedge clk);
            RL = 1'b0;
        end
    endtask

    // Hold rst high for one rising edge; the model is cleared to match.
    task do_reset;
        integer r;
        begin
            @(negedge clk);
            rst = 1'b1;
            @(posedge clk);
            #1;
            for (r = 0; r < NUM_REGS; r = r + 1) expected[r] = 32'd0;
            @(negedge clk);
            rst = 1'b0;
        end
    endtask

    // ------------------------------------------------------------------
    // Test sequence
    // ------------------------------------------------------------------
    initial begin
        $dumpfile("project2.vcd");
        $dumpvars(0, registerFile_tb);

        for (i = 0; i < NUM_REGS; i = i + 1) expected[i] = 32'd0;

        $display("==============================================================");
        $display(" ECE4375 Project 2 - 32 x 32 register file testbench");
        $display("==============================================================");

        // T1 ----------------------------------------------------------
        begin_test("T1  reset: all 32 registers read 0 on busA and busB");
        do_reset;
        read_all;
        end_test;

        // T2 ----------------------------------------------------------
        begin_test("T2  write R0-R31 one at a time; after each write read all 32 on both buses");
        for (k = 0; k < NUM_REGS; k = k + 1) begin
            write_reg(k, pattern(k));
            read_all;
        end
        end_test;

        // T3 ----------------------------------------------------------
        begin_test("T3  read every register on busA and busB");
        $display("    reg   busA       busB       expected");
        for (i = 0; i < NUM_REGS; i = i + 1) begin
            read_check(i, i);
            $display("    R%02d   %h   %h   %h  %0s", i, busA, busB, expected[i],
                     (busA === expected[i] && busB === expected[i]) ? "OK" : "MISMATCH");
        end
        end_test;

        // T4 ----------------------------------------------------------
        begin_test("T4  independent read ports: all 32 x 32 (AA, BA) combinations");
        for (i = 0; i < NUM_REGS; i = i + 1)
            for (j = 0; j < NUM_REGS; j = j + 1)
                read_check(i, j);
        end_test;

        // T5 ----------------------------------------------------------
        begin_test("T5  write the complement of T2's data to R0-R31 (every bit 0 and 1)");
        for (k = 0; k < NUM_REGS; k = k + 1)
            write_reg(k, ~pattern(k));
        read_all;
        end_test;

        // T6 ----------------------------------------------------------
        begin_test("T6  RL = 0: D and DA change for 32 clocks, no register changes");
        for (k = 0; k < NUM_REGS; k = k + 1) begin
            @(negedge clk);
            RL = 1'b0;
            DA = k;
            D  = 32'hDEAD_0000 | k;
        end
        @(posedge clk); #1;
        read_all;
        end_test;

        // T7 ----------------------------------------------------------
        begin_test("T7  R0 accepts a write: write 0xFFFFFFFF to R0");
        write_reg(5'd0, 32'hFFFF_FFFF);
        read_check(5'd0, 5'd0);
        read_all;            // and nothing else changed
        end_test;

        // T8 ----------------------------------------------------------
        begin_test("T8  write timing: R7 shows old value before the edge, new value after");
        AA = 5'd7; BA = 5'd7;
        @(negedge clk);
        DA = 5'd7; D = 32'h1234_5678; RL = 1'b1;
        #1;   // inputs set, clock edge not yet reached
        check("busA", 5'd7, busA, expected[7]);   // still old value
        check("busB", 5'd7, busB, expected[7]);
        @(posedge clk); #1;
        expected[7] = 32'h1234_5678;
        check("busA", 5'd7, busA, expected[7]);   // new value right after edge
        check("busB", 5'd7, busB, expected[7]);
        @(negedge clk); RL = 1'b0;
        read_all;
        end_test;

        // T9 ----------------------------------------------------------
        begin_test("T9  overwrite: write R31 three times, last value kept");
        write_reg(5'd31, 32'h0000_0001);
        write_reg(5'd31, 32'h8000_0000);
        write_reg(5'd31, 32'hCAFE_F00D);
        read_check(5'd31, 5'd31);
        read_all;
        end_test;

        // T10 ---------------------------------------------------------
        begin_test("T10 reset clears registers that hold data");
        do_reset;
        read_all;
        end_test;

        // T11 ---------------------------------------------------------
        begin_test("T11 reset wins over a load: rst and RL on the same edge, DA = 9 -> R9 = 0");
        write_reg(5'd9, 32'h1357_9BDF);      // give R9 a nonzero value first
        read_check(5'd9, 5'd9);
        @(negedge clk);
        rst = 1'b1;                          // reset and a load to R9 together
        RL  = 1'b1;
        DA  = 5'd9;
        D   = 32'hFFFF_0009;
        @(posedge clk);
        #1;
        for (i = 0; i < NUM_REGS; i = i + 1) expected[i] = 32'd0;
        read_check(5'd9, 5'd9);              // R9 must be 0, not D
        read_all;                            // every other register is 0 too
        @(negedge clk);
        rst = 1'b0;
        RL  = 1'b0;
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
