/*

Name: Nicholas Soliz
Assignment: Project 3

*/

// ============================================================================
// File    : alu_tb.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : November 2026
// Purpose : Self-checking testbench for alu (32-bit ALU with Z, N, C, V).
//
// Run (Icarus Verilog, from this folder):
//   iverilog -o project3.vvp alu_tb.v
//   vvp project3.vvp
// alu_tb.v includes alu.v (below), so only the testbench file needs to be
// compiled. Compiling both files (iverilog -o project3.vvp alu_tb.v alu.v)
// also works because alu.v has an include guard.
//
// How it checks
//   The testbench has its own reference model of the ALU. The model computes
//   the expected result and flags a different way from the design (64-bit
//   arithmetic and signed range checks instead of carry and sign-bit logic),
//   so a mistake in the design is not copied into the expected values.
//   For every operation:
//     1. Inputs are applied after a falling clock edge.
//     2. The result is checked right away (it is combinational).
//     3. The flags are checked before the rising edge: they must still hold
//        the previous values (they only change on the clock edge).
//     4. After the rising edge, the flags are checked again: each flag the
//        operation affects has its new value and every other flag is
//        unchanged (appendix table).
//   Comparisons use !== so unknown (X) or floating (Z) bits count as errors.
//
// Tests
//   T1  Reset clears Z, N, C, V; an unused opcode outputs 0.
//   T2  LD passes busA through and changes no flags.
//   T3  ADD: carry, overflow (pos + pos, neg + neg), zero, negative.
//   T4  SUB: borrow / no borrow, overflow (pos - neg, neg - pos), equal.
//   T5  AND, OR, XOR, NOT: zero and nonzero results; N, C, V unchanged.
//   T6  SL: shift by 0, 1, 4, 31, 32, 33 and 0xFFFFFFFF; carry out.
//   T7  SR: shift by 0, 1, 4, 31, 32 and a large amount; 0s shift in.
//   T8  Every unused opcode outputs 0 and changes no flags.
//   T9  1,000 random operations checked against the model.
//   T10 Reset clears flags that are set.
// ============================================================================

// Pull in the ALU design so this testbench compiles on its own.
`include "alu.v"

`timescale 1ns/1ps

module alu_tb;

    // ------------------------------------------------------------------
    // Clock and DUT signals
    // ------------------------------------------------------------------
    localparam integer CLK_PERIOD = 10;   // 10 ns clock

    localparam [4:0] OP_LD  = 5'h01, OP_ADD = 5'h03, OP_SUB = 5'h04,
                     OP_AND = 5'h05, OP_OR  = 5'h06, OP_XOR = 5'h07,
                     OP_NOT = 5'h08, OP_SL  = 5'h09, OP_SR  = 5'h0A;

    reg         clk = 1'b0;
    reg         rst = 1'b0;
    reg  [4:0]  opcode = 5'h00;
    reg  [31:0] busA = 32'd0;
    reg  [31:0] busB = 32'd0;
    wire [31:0] result;
    wire        Z, N, C, V;

    alu dut (
        .clk(clk), .rst(rst), .opcode(opcode), .busA(busA), .busB(busB),
        .result(result), .Z(Z), .N(N), .C(C), .V(V)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ------------------------------------------------------------------
    // Reference model state and counters
    // ------------------------------------------------------------------
    reg     mZ = 1'b0, mN = 1'b0, mC = 1'b0, mV = 1'b0;  // expected flags
    integer checks = 0, errors = 0, testErrors = 0;
    integer testsPassed = 0, testsFailed = 0;
    integer i, seed;
    reg     verbose = 1'b1;          // print a line for each operation

    // Operation name for the printout.
    function [8*4-1:0] opName(input [4:0] op);
        case (op)
            OP_LD:  opName = "LD  ";  OP_ADD: opName = "ADD ";
            OP_SUB: opName = "SUB ";  OP_AND: opName = "AND ";
            OP_OR:  opName = "OR  ";  OP_XOR: opName = "XOR ";
            OP_NOT: opName = "NOT ";  OP_SL:  opName = "SL  ";
            OP_SR:  opName = "SR  ";  default: opName = "--  ";
        endcase
    endfunction

    // Which flags an operation affects, from the appendix: {Z, N, C, V}.
    function [3:0] affects(input [4:0] op);
        case (op)
            OP_ADD, OP_SUB:                 affects = 4'b1111;
            OP_AND, OP_OR, OP_XOR, OP_NOT,
            OP_SR:                          affects = 4'b1000;
            OP_SL:                          affects = 4'b1010;
            default:                        affects = 4'b0000;   // LD, unused
        endcase
    endfunction

    // Expected result, computed with 64-bit arithmetic.
    function [31:0] modelResult(input [4:0] op, input [31:0] a, input [31:0] b);
        reg [63:0] wide;
        begin
            case (op)
                OP_LD:  modelResult = a;
                OP_ADD: begin wide = {32'd0, a} + {32'd0, b}; modelResult = wide[31:0]; end
                OP_SUB: begin wide = {32'd0, a} - {32'd0, b}; modelResult = wide[31:0]; end
                OP_AND: modelResult = a & b;
                OP_OR:  modelResult = a | b;
                OP_XOR: modelResult = a ^ b;
                OP_NOT: modelResult = ~a;
                OP_SL:  modelResult = (b >= 32) ? 32'd0 : (a << b[4:0]);
                OP_SR:  modelResult = (b >= 32) ? 32'd0 : (a >> b[4:0]);
                default: modelResult = 32'd0;
            endcase
        end
    endfunction

    // Expected carry: ADD = sum does not fit in 32 bits; SUB = no borrow
    // (a >= b unsigned); SL = last bit shifted out of bit 31.
    function modelCarry(input [4:0] op, input [31:0] a, input [31:0] b);
        reg [63:0] wide;
        begin
            case (op)
                OP_ADD: begin wide = {32'd0, a} + {32'd0, b}; modelCarry = (wide > 64'hFFFF_FFFF); end
                OP_SUB: modelCarry = (a >= b);
                OP_SL:  modelCarry = (b >= 1 && b <= 32) ? a[32 - b] : 1'b0;
                default: modelCarry = 1'b0;
            endcase
        end
    endfunction

    // Expected overflow: the true signed answer is outside the 32-bit
    // signed range -2^31 .. 2^31-1.
    function modelOverflow(input [4:0] op, input [31:0] a, input [31:0] b);
        reg signed [63:0] sa, sb, s;
        begin
            sa = {{32{a[31]}}, a};
            sb = {{32{b[31]}}, b};
            case (op)
                OP_ADD:  s = sa + sb;
                OP_SUB:  s = sa - sb;
                default: s = 64'sd0;
            endcase
            modelOverflow = (s > 64'sd2147483647) || (s < -64'sd2147483648);
        end
    endfunction

    // ------------------------------------------------------------------
    // Check helpers
    // ------------------------------------------------------------------
    task check(input [8*12-1:0] what, input [31:0] got, input [31:0] want);
        begin
            checks = checks + 1;
            if (got !== want) begin
                errors = errors + 1;
                testErrors = testErrors + 1;
                if (testErrors <= 10)
                    $display("    ERROR @%0t: %0s = %h, expected %h", $time, what, got, want);
            end
        end
    endtask

    task check_flags(input [8*12-1:0] when);
        begin
            checks = checks + 1;
            if ({Z, N, C, V} !== {mZ, mN, mC, mV}) begin
                errors = errors + 1;
                testErrors = testErrors + 1;
                if (testErrors <= 10)
                    $display("    ERROR @%0t: flags %0s: ZNCV = %b%b%b%b, expected %b%b%b%b",
                             $time, when, Z, N, C, V, mZ, mN, mC, mV);
            end
        end
    endtask

    // Apply one operation and check it (steps 1-4 in the header).
    task run_op(input [4:0] op, input [31:0] a, input [31:0] b);
        reg [31:0] expResult;
        reg [3:0]  upd;
        begin
            @(negedge clk);
            opcode = op; busA = a; busB = b;
            #1;
            expResult = modelResult(op, a, b);
            check("result", result, expResult);
            check_flags("before edge");          // must still be the old flags

            @(posedge clk);
            #1;
            upd = affects(op);
            if (upd[3]) mZ = (expResult == 32'd0);
            if (upd[2]) mN = expResult[31];
            if (upd[1]) mC = modelCarry(op, a, b);
            if (upd[0]) mV = modelOverflow(op, a, b);
            check_flags("after edge");

            if (verbose)
                $display("    %0s op=%h  A=%h  B=%h  -> result=%h  ZNCV=%b%b%b%b  %0s",
                         opName(op), op, a, b, result, Z, N, C, V,
                         (result === expResult && {Z, N, C, V} === {mZ, mN, mC, mV}) ? "OK" : "MISMATCH");
        end
    endtask

    // Hold rst for one rising edge.
    task do_reset;
        begin
            @(negedge clk);
            rst = 1'b1;
            @(posedge clk);
            #1;
            mZ = 1'b0; mN = 1'b0; mC = 1'b0; mV = 1'b0;
            @(negedge clk);
            rst = 1'b0;
        end
    endtask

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

    // ------------------------------------------------------------------
    // Test sequence
    // ------------------------------------------------------------------
    initial begin
        $dumpfile("project3.vcd");
        $dumpvars(0, alu_tb);

        $display("==============================================================");
        $display(" ECE4375 Project 3 - 32-bit ALU testbench");
        $display(" Flags are shown as ZNCV after the rising clock edge.");
        $display("==============================================================");

        // T1 ----------------------------------------------------------
        begin_test("T1  reset clears Z, N, C, V; unused opcode 0x00 outputs 0");
        do_reset;
        check_flags("after reset");
        run_op(5'h00, 32'hFFFF_FFFF, 32'hFFFF_FFFF);
        end_test;

        // T2 ----------------------------------------------------------
        begin_test("T2  LD passes busA through and changes no flags");
        run_op(OP_ADD, 32'h8000_0000, 32'h8000_0000);   // set Z, C, V first
        run_op(OP_LD,  32'h1234_5678, 32'hFFFF_FFFF);   // busB ignored
        run_op(OP_LD,  32'h0000_0000, 32'h0000_0001);   // zero result, Z still 1
        run_op(OP_LD,  32'hFFFF_FFFF, 32'h0000_0000);   // negative, N still 0
        end_test;

        // T3 ----------------------------------------------------------
        begin_test("T3  ADD: plain, zero, carry, overflow, negative");
        run_op(OP_ADD, 32'd5,         32'd3);           // 8, no flags
        run_op(OP_ADD, 32'd0,         32'd0);           // 0 -> Z
        run_op(OP_ADD, 32'hFFFF_FFFF, 32'd1);           // 0, carry -> Z C
        run_op(OP_ADD, 32'h7FFF_FFFF, 32'd1);           // pos + pos = neg -> N V
        run_op(OP_ADD, 32'h8000_0001, 32'h8000_0001);   // neg + neg = pos -> C V
        run_op(OP_ADD, 32'hFFFF_FFFE, 32'hFFFF_FFFF);   // -2 + -1 = -3 -> N C
        run_op(OP_ADD, 32'h8000_0000, 32'h7FFF_FFFF);   // = -1 -> N
        end_test;

        // T4 ----------------------------------------------------------
        begin_test("T4  SUB: no borrow (C=1), borrow (C=0), zero, overflow");
        run_op(OP_SUB, 32'd5,         32'd3);           // 2, no borrow -> C
        run_op(OP_SUB, 32'd3,         32'd5);           // -2, borrow -> N
        run_op(OP_SUB, 32'h1234_5678, 32'h1234_5678);   // 0 -> Z C
        run_op(OP_SUB, 32'h8000_0000, 32'd1);           // neg - pos = pos -> C V
        run_op(OP_SUB, 32'h7FFF_FFFF, 32'hFFFF_FFFF);   // pos - neg = neg -> N V
        run_op(OP_SUB, 32'd0,         32'd0);           // 0 - 0 -> Z C
        run_op(OP_SUB, 32'd0,         32'd1);           // -1 -> N (borrow)
        run_op(OP_SUB, 32'hFFFF_FFFF, 32'd1);           // Lesson 6 example -> N C
        end_test;

        // T5 ----------------------------------------------------------
        begin_test("T5  AND, OR, XOR, NOT: only Z changes");
        run_op(OP_SUB, 32'h7FFF_FFFF, 32'hFFFF_FFFF);   // set N, V (C = 0)
        run_op(OP_AND, 32'hF0F0_F0F0, 32'h0F0F_0F0F);   // 0 -> Z
        run_op(OP_AND, 32'hF234_012F, 32'h0000_00FF);   // 0x2F (Lesson 11 mask)
        run_op(OP_OR,  32'h0000_0000, 32'h0000_0000);   // 0 -> Z
        run_op(OP_OR,  32'hF0F0_0000, 32'h0000_0F0F);   // negative, N held
        run_op(OP_ADD, 32'h8000_0000, 32'h8000_0000);   // set Z, C, V (N = 0)
        run_op(OP_XOR, 32'hAAAA_5555, 32'hAAAA_5555);   // 0 -> Z
        run_op(OP_XOR, 32'hFFFF_0000, 32'h0000_FFFF);   // 0xFFFFFFFF, N held at 0
        run_op(OP_NOT, 32'hFFFF_FFFF, 32'h1234_5678);   // 0 -> Z; busB ignored
        run_op(OP_NOT, 32'h0000_0000, 32'd0);           // 0xFFFFFFFF
        end_test;

        // T6 ----------------------------------------------------------
        begin_test("T6  SL: shift left by busB; C = last bit shifted out");
        run_op(OP_SUB, 32'h7FFF_FFFF, 32'hFFFF_FFFF);   // set N, V (C = 0)
        run_op(OP_SL,  32'h8000_0001, 32'd0);           // by 0: unchanged, C = 0
        run_op(OP_SL,  32'h8000_0001, 32'd1);           // C = 1 (bit 31 out)
        run_op(OP_SL,  32'h1234_5678, 32'd4);           // 0x23456780, C = 1
        run_op(OP_SL,  32'h0000_0003, 32'd31);          // 0x80000000, C = 1
        run_op(OP_SL,  32'h0000_0001, 32'd32);          // 0, C = bit 0 = 1 -> Z C
        run_op(OP_SL,  32'hFFFF_FFFF, 32'd33);          // 0, C = 0 -> Z
        run_op(OP_SL,  32'hFFFF_FFFF, 32'hFFFF_FFFF);   // huge shift -> 0, Z
        run_op(OP_SL,  32'h4000_0000, 32'd1);           // 0x80000000, C = 0
        end_test;

        // T7 ----------------------------------------------------------
        begin_test("T7  SR: logical shift right by busB (0s shift in); only Z changes");
        run_op(OP_ADD, 32'hFFFF_FFFF, 32'h8000_0000);   // set C, V, N = 0
        run_op(OP_SR,  32'h8000_0000, 32'd4);           // 0x08000000 (0 in at MSB)
        run_op(OP_SR,  32'h8765_4321, 32'd0);           // by 0: unchanged
        run_op(OP_SR,  32'h8765_4321, 32'd1);           // 0x43B2A190
        run_op(OP_SR,  32'h8000_0000, 32'd31);          // 0x00000001
        run_op(OP_SR,  32'hFFFF_FFFF, 32'd32);          // 0 -> Z
        run_op(OP_SR,  32'hFFFF_FFFF, 32'h0001_0000);   // large shift -> 0, Z
        run_op(OP_SR,  32'h0000_0001, 32'd1);           // 0 -> Z
        end_test;

        // T8 ----------------------------------------------------------
        begin_test("T8  every unused opcode: result 0, no flags change");
        run_op(OP_SUB, 32'h7FFF_FFFF, 32'hFFFF_FFFF);   // set N, V
        verbose = 1'b0;
        for (i = 0; i < 32; i = i + 1)
            if (affects(i) == 4'b0000 && i != OP_LD)
                run_op(i, 32'hDEAD_BEEF, 32'h0000_0001);
        verbose = 1'b1;
        $display("    (23 unused opcodes: 0x00, 0x02, 0x0B-0x1F)");
        end_test;

        // T9 ----------------------------------------------------------
        begin_test("T9  1,000 random operations (all nine opcodes)");
        verbose = 1'b0;
        seed = 4375;
        for (i = 0; i < 1000; i = i + 1) begin : rnd
            reg [4:0]  op;
            reg [31:0] a, b;
            case ($unsigned($random(seed)) % 9)
                0: op = OP_LD;  1: op = OP_ADD; 2: op = OP_SUB;
                3: op = OP_AND; 4: op = OP_OR;  5: op = OP_XOR;
                6: op = OP_NOT; 7: op = OP_SL;  default: op = OP_SR;
            endcase
            a = $random(seed);
            b = $random(seed);
            // Keep most shift amounts in 0-40 so shifted results are not all 0.
            if ((op == OP_SL || op == OP_SR) && (i % 4 != 0))
                b = $unsigned($random(seed)) % 41;
            // Some equal operands so SUB, AND and XOR also produce 0.
            if (i % 10 == 0) b = a;
            run_op(op, a, b);
        end
        verbose = 1'b1;
        end_test;

        // T10 ---------------------------------------------------------
        begin_test("T10 reset clears flags that are set");
        run_op(OP_ADD, 32'h8000_0000, 32'h8000_0000);   // Z C V
        run_op(OP_SUB, 32'h7FFF_FFFF, 32'hFFFF_FFFF);   // N V
        do_reset;
        check_flags("after reset");
        $display("    after reset: ZNCV=%b%b%b%b", Z, N, C, V);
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
