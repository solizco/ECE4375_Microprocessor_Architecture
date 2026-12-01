// File   : main_tb.v
// Author : Nicholas Soliz
// Course : ECE4375/5375 Microprocessor Architecture - Project 1
// Date   : October 2026
//
// main_tb - self-checking testbench for the vending machine (main).
// Run:  iverilog -o project1.vvp main_tb.v && vvp project1.vvp
// Prices: bev1 = 50, bev2 = 75, bev3 = 110 cents.
//
// CLOCK ASSUMPTION: the design is clocked with a 20-unit period so that every
// one-clock output pulse is 20 units wide. This testbench measures the clock
// period and the width of every output pulse in time units and fails if
// either is not 20.
//
// Every test checks
//   - beverages released and coins returned (count and largest-first order)
//   - money conservation:
//       start balance + coins inserted
//         = beverage prices + change returned + coins rejected
//           + balance left in the machine + balance discarded by reset
//   - number of `done` pulses from chgDispenser (one per payout)
//   - pulse rules: 20-unit pulses, one coin at a time, machine idle at the end
// Instead of fixed delays, each step waits until the machine has been quiet
// for several clocks, with an upper bound that flags a hang as an error.
`include "main.v"
`timescale 1ns/1ns

module main_tb;
    localparam integer CLK_PERIOD  = 20;   // required: output pulses = 1 clock
    localparam integer PULSE_WIDTH = 20;   // width of every input/output pulse
    localparam integer PRICE1 = 50, PRICE2 = 75, PRICE3 = 110;

    reg  clk = 1'b0, rst = 1'b1, cancel = 1'b0;
    reg  inquarter = 1'b0, indime = 1'b0, innickel = 1'b0;
    reg  inbev1 = 1'b0, inbev2 = 1'b0, inbev3 = 1'b0;
    wire outquarter, outdime, outnickel, outbev1, outbev2, outbev3;
    wire busy, coinReject;

    main dut (
        .clk(clk), .rst(rst),
        .inquarter(inquarter), .indime(indime), .innickel(innickel),
        .inbev1(inbev1), .inbev2(inbev2), .inbev3(inbev3), .cancel(cancel),
        .outquarter(outquarter), .outdime(outdime), .outnickel(outnickel),
        .outbev1(outbev1), .outbev2(outbev2), .outbev3(outbev3),
        .busy(busy), .coinReject(coinReject)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ------------------------------------------------------------------
    // Scoreboard
    // ------------------------------------------------------------------
    integer nQ, nD, nN, cents;          // coins returned this test
    integer nB1, nB2, nB3;              // beverages dispensed this test
    integer nRej, rejCents;             // coins rejected this test
    integer nDone;                      // chgDispenser done pulses this test
    integer inserted;                   // cents inserted this test
    integer startBal;                   // machine balance when the test began
    integer discarded;                  // balance cleared by a reset this test
    integer lastCoinValue = 0;          // value of the most recent coin inserted
    integer lastRank;                   // 3 = Q, 2 = D, 1 = N (must not rise)
    integer orderErr;                   // coins returned out of order
    integer protoErr = 0;               // pulse-rule violations this test
    integer fails = 0, passes = 0, err;

    task automatic logCoin(input integer value, input integer rank);
        begin
            cents = cents + value;
            if (rank > lastRank) orderErr = orderErr + 1;
            lastRank = rank;
        end
    endtask

    always @(posedge outquarter) begin nQ = nQ + 1; logCoin(25, 3); end
    always @(posedge outdime)    begin nD = nD + 1; logCoin(10, 2); end
    always @(posedge outnickel)  begin nN = nN + 1; logCoin(5, 1);  end
    always @(posedge outbev1) nB1 = nB1 + 1;
    always @(posedge outbev2) nB2 = nB2 + 1;
    always @(posedge outbev3) nB3 = nB3 + 1;
    always @(posedge coinReject) begin nRej = nRej + 1; rejCents = rejCents + lastCoinValue; end
    always @(posedge dut.payoutDone) nDone = nDone + 1;

    // ------------------------------------------------------------------
    // Pulse-rule checks
    // ------------------------------------------------------------------
    wire [6:0] outs = {outquarter, outdime, outnickel, outbev1, outbev2, outbev3, coinReject};

    function [8*10-1:0] outName(input integer bitIndex);
        case (bitIndex)
            6: outName = "outquarter";  5: outName = "outdime";
            4: outName = "outnickel";   3: outName = "outbev1";
            2: outName = "outbev2";     1: outName = "outbev3";
            default: outName = "coinReject";
        endcase
    endfunction

    // Every output pulse must be exactly PULSE_WIDTH time units wide.
    // Only real 0 -> 1 -> 0 pulses are measured (the X -> 0 change at the
    // first reset clock is not a pulse).
    genvar g;
    generate
        for (g = 0; g < 7; g = g + 1) begin : g_width
            realtime riseT;
            reg      high = 1'b0;
            always @(posedge outs[g]) begin
                if (outs[g] === 1'b1) begin riseT = $realtime; high = 1'b1; end
            end
            always @(negedge outs[g]) begin
                if (high && $realtime - riseT != PULSE_WIDTH) begin
                    $display("    ERROR @%0t: %0s pulse was %0t units, expected %0d",
                             $time, outName(g), $realtime - riseT, PULSE_WIDTH);
                    protoErr = protoErr + 1;
                end
                high = 1'b0;
            end
        end
    endgenerate

    // Only one coin may be released at a time.
    always @(posedge clk) begin
        #1;  // sample after registered outputs settle
        if (outquarter + outdime + outnickel > 1) begin
            $display("    ERROR @%0t: two coins released at once", $time);
            protoErr = protoErr + 1;
        end
    end

    // ------------------------------------------------------------------
    // Stimulus
    // ------------------------------------------------------------------
    localparam Q = 0, D = 1, N = 2, BEV1 = 3, BEV2 = 4, BEV3 = 5, CANCEL = 6;

    function integer coinCents(input integer which);
        case (which)
            Q: coinCents = 25;  D: coinCents = 10;  N: coinCents = 5;
            default: coinCents = 0;
        endcase
    endfunction

    // Set or clear one input line; coins are added to the `inserted` total.
    task automatic drive(input integer which, input reg value);
        begin
            case (which)
                Q:    inquarter = value;   D:    indime = value;
                N:    innickel  = value;   BEV1: inbev1 = value;
                BEV2: inbev2    = value;   BEV3: inbev3 = value;
                CANCEL: cancel  = value;
            endcase
            if (value && coinCents(which) != 0) begin
                inserted      = inserted + coinCents(which);
                lastCoinValue = coinCents(which);
            end
        end
    endtask

    // A 20-unit pulse on one line, aligned to the falling clock edge.
    task automatic pulse(input integer which);
        begin
            @(negedge clk);
            drive(which, 1'b1);
            #(PULSE_WIDTH) drive(which, 1'b0);
            @(negedge clk);
        end
    endtask

    // Two 20-unit pulses back to back: `second` rises as `first` falls.
    task automatic pulseBackToBack(input integer first, input integer second);
        begin
            @(negedge clk);
            drive(first, 1'b1);
            #(PULSE_WIDTH) begin drive(first, 1'b0); drive(second, 1'b1); end
            #(PULSE_WIDTH) drive(second, 1'b0);
            @(negedge clk);
        end
    endtask

    // Two 20-unit pulses in the same clock.
    task automatic pulseTogether(input integer a, input integer b);
        begin
            @(negedge clk);
            drive(a, 1'b1); drive(b, 1'b1);
            #(PULSE_WIDTH) begin drive(a, 1'b0); drive(b, 1'b0); end
            @(negedge clk);
        end
    endtask

    task automatic insert(input integer coin, input integer count);
        integer i;
        begin
            for (i = 0; i < count; i = i + 1) pulse(coin);
        end
    endtask

    // Assert rst for two clocks; the balance it clears is recorded.
    task automatic pulseReset;
        begin
            @(negedge clk);
            discarded = discarded + dut.monCount;
            rst = 1'b1;
            repeat (2) @(negedge clk);
            rst = 1'b0;
        end
    endtask

    // Bounded wait: return after 8 clocks with no output activity and the
    // machine not busy, or report a timeout after 400 clocks.
    task automatic waitQuiet;
        integer quiet, cycles;
        begin
            quiet = 0; cycles = 0;
            while (quiet < 8 && cycles < 400) begin
                @(posedge clk); #1;
                cycles = cycles + 1;
                if (outs == 7'b0 && !busy) quiet = quiet + 1; else quiet = 0;
            end
            if (cycles >= 400) begin
                $display("    ERROR: timeout waiting for the machine to go idle");
                protoErr = protoErr + 1;
            end
        end
    endtask

    task automatic begin_test(input [8*76-1:0] title);
        begin
            $display("%0s", title);
            nQ = 0; nD = 0; nN = 0; cents = 0; nB1 = 0; nB2 = 0; nB3 = 0;
            nRej = 0; rejCents = 0; nDone = 0; inserted = 0; discarded = 0;
            startBal = dut.monCount;
            lastRank = 3; orderErr = 0; protoErr = 0;
        end
    endtask

    // Expected: beverages b1/b2/b3, coins returned q/d/n, coins rejected,
    // done pulses, and the balance left in the machine.
    task automatic expect_result(input integer b1, input integer b2, input integer b3,
                                 input integer q, input integer d, input integer n,
                                 input integer rej, input integer done,
                                 input integer endBal);
        integer moneyIn, moneyOut, bal;
        begin
            err = protoErr;
            bal = dut.monCount;
            $display("    got:      bev %0d/%0d/%0d  change Q=%0d D=%0d N=%0d (%0d c)  rejected %0d  done %0d  balance %0d",
                     nB1, nB2, nB3, nQ, nD, nN, cents, nRej, nDone, bal);
            if (nB1 != b1 || nB2 != b2 || nB3 != b3 || nQ != q || nD != d || nN != n ||
                nRej != rej || nDone != done || bal != endBal) begin
                $display("    expected: bev %0d/%0d/%0d  change Q=%0d D=%0d N=%0d (%0d c)  rejected %0d  done %0d  balance %0d",
                         b1, b2, b3, q, d, n, 25*q + 10*d + 5*n, rej, done, endBal);
                err = err + 1;
            end
            if (orderErr != 0) begin
                $display("    ERROR: coins not returned largest-first");
                err = err + 1;
            end
            moneyIn  = startBal + inserted;
            moneyOut = PRICE1*nB1 + PRICE2*nB2 + PRICE3*nB3 + cents + rejCents + bal + discarded;
            if (moneyIn != moneyOut) begin
                $display("    ERROR: money not conserved: in %0d c, accounted for %0d c", moneyIn, moneyOut);
                err = err + 1;
            end
            if (busy || outs != 7'b0) begin
                $display("    ERROR: machine not idle at the end of the test");
                err = err + 1;
            end
            if (err == 0) begin $display("    PASS"); passes = passes + 1; end
            else          begin $display("    FAIL"); fails  = fails  + 1; end
        end
    endtask

    // ------------------------------------------------------------------
    // Test sequence
    // ------------------------------------------------------------------
    realtime t0, t1;
    initial begin
        $dumpfile("project1.vcd");
        $dumpvars(0, main_tb);

        // Clock-period check (the 20-unit pulse widths depend on it).
        @(posedge clk) t0 = $realtime;
        @(posedge clk) t1 = $realtime;
        if (t1 - t0 != CLK_PERIOD) begin
            $display("FAIL: clock period is %0t units; the design requires %0d", t1 - t0, CLK_PERIOD);
            $finish;
        end
        $display("Clock period = %0t units (required %0d)", t1 - t0, CLK_PERIOD);

        repeat (2) @(posedge clk);
        @(negedge clk) rst = 1'b0;

        //            bev1/2/3  Q  D  N  rej done bal
        begin_test("T1  outputs idle after reset");
        waitQuiet;
        expect_result(0,0,0, 0,0,0, 0, 0, 0);

        begin_test("T2  insert 2Q + N (55c), cancel -> refund Q,Q,N");
        insert(Q, 2); insert(N, 1);
        pulse(CANCEL); waitQuiet;
        expect_result(0,0,0, 2,0,1, 0, 1, 0);

        begin_test("T3  cancel with nothing inserted -> no coins");
        pulse(CANCEL); waitQuiet;
        expect_result(0,0,0, 0,0,0, 0, 1, 0);

        begin_test("T4  insert D + N (15c), try bev1, bev2, bev3 -> all refused");
        insert(D, 1); insert(N, 1);
        pulse(BEV1); waitQuiet;
        pulse(BEV2); waitQuiet;
        pulse(BEV3); waitQuiet;
        expect_result(0,0,0, 0,0,0, 0, 0, 15);

        begin_test("T5  same 15c kept; cancel -> refund D,N");
        pulse(CANCEL); waitQuiet;
        expect_result(0,0,0, 0,1,1, 0, 1, 0);

        begin_test("T6  2Q (50c) exact for bev1 -> bev1, no change");
        insert(Q, 2);
        pulse(BEV1); waitQuiet;
        expect_result(1,0,0, 0,0,0, 0, 1, 0);

        begin_test("T7  4Q (100c) buy bev2 (75c) -> change Q");
        insert(Q, 4);
        pulse(BEV2); waitQuiet;
        expect_result(0,1,0, 1,0,0, 0, 1, 0);

        begin_test("T8  6Q (150c) buy bev3 (110c) -> change Q,D,N (40c)");
        insert(Q, 6);
        pulse(BEV3); waitQuiet;
        expect_result(0,0,1, 1,1,1, 0, 1, 0);

        begin_test("T9  2Q + D (60c) not enough for bev2; add 2Q (110c), buy bev2 -> Q,D");
        insert(Q, 2); insert(D, 1);
        pulse(BEV2); waitQuiet;
        insert(Q, 2);
        pulse(BEV2); waitQuiet;
        expect_result(0,1,0, 1,1,0, 0, 1, 0);

        begin_test("T10 10Q (250c) buy bev1 (50c) -> change 8Q (200c)");
        insert(Q, 10);
        pulse(BEV1); waitQuiet;
        expect_result(1,0,0, 8,0,0, 0, 1, 0);

        begin_test("T11 one beverage per transaction: select again with no coins");
        pulse(BEV1); waitQuiet;
        pulse(BEV3); waitQuiet;
        expect_result(0,0,0, 0,0,0, 0, 0, 0);

        begin_test("T12 7N (35c), cancel -> refund Q,D");
        insert(N, 7);
        pulse(CANCEL); waitQuiet;
        expect_result(0,0,0, 1,1,0, 0, 1, 0);

        begin_test("T13 4Q + D (110c) exact for bev3 -> bev3, no change");
        insert(Q, 4); insert(D, 1);
        pulse(BEV3); waitQuiet;
        expect_result(0,0,1, 0,0,0, 0, 1, 0);

        begin_test("T14 8Q (200c), bev1 then bev2 back to back -> only bev1, change 6Q");
        insert(Q, 8);
        pulseBackToBack(BEV1, BEV2); waitQuiet;
        expect_result(1,0,0, 6,0,0, 0, 1, 0);

        begin_test("T15 4Q (100c), bev1 then a quarter back to back -> bev1, 2Q, coin rejected");
        insert(Q, 4);
        pulseBackToBack(BEV1, Q); waitQuiet;
        expect_result(1,0,0, 2,0,0, 1, 1, 0);

        begin_test("T16 10Q, buy bev1, dime inserted during payout -> 8Q, dime rejected");
        insert(Q, 10);
        pulse(BEV1);
        pulse(D); waitQuiet;
        expect_result(1,0,0, 8,0,0, 1, 1, 0);

        begin_test("T17 3Q (75c), bev1 and cancel in the same clock -> cancel wins, 3Q back");
        insert(Q, 3);
        pulseTogether(BEV1, CANCEL); waitQuiet;
        expect_result(0,0,0, 3,0,0, 0, 1, 0);

        begin_test("T18 2Q (50c), bev1 and a quarter in the same clock -> bev1, coin rejected");
        insert(Q, 2);
        pulseTogether(BEV1, Q); waitQuiet;
        expect_result(1,0,0, 0,0,0, 1, 1, 0);

        begin_test("T19 2Q, cancel and a dime in the same clock -> refund Q,Q,D (60c)");
        insert(Q, 2);
        pulseTogether(CANCEL, D); waitQuiet;
        expect_result(0,0,0, 2,1,0, 0, 1, 0);

        begin_test("T20 3Q (75c) then reset -> balance cleared; cancel returns nothing");
        insert(Q, 3);
        pulseReset;
        pulse(CANCEL); waitQuiet;
        expect_result(0,0,0, 0,0,0, 0, 1, 0);

        begin_test("T21 41Q: 40Q fill the counter (1000c), 41st rejected; cancel -> 40Q");
        insert(Q, 41);
        pulse(CANCEL); waitQuiet;
        expect_result(0,0,0, 40,0,0, 1, 1, 0);

        $display("--------------------------------------------------------------");
        if (fails == 0) $display("PASS: all %0d vending machine tests passed", passes);
        else            $display("FAIL: %0d of %0d tests failed", fails, passes + fails);
        $finish;
    end
endmodule
