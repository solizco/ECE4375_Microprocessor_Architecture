// File   : main.v
// Author : Nicholas Soliz
// Course : ECE4375/5375 Microprocessor Architecture - Project 1
// Date   : October 2026
//
// main - top level of the vending machine controller.
// Ties coinCounter, bevDispenser and chgDispenser together and adds the
// cancel input. Controller FSM:
//   ST_IDLE   : coins, selections and cancel are accepted
//   ST_PAYOUT : change (after a sale) or a full refund (after cancel) is
//               being returned by chgDispenser
//   ST_CLEAR  : one clock that clears the money total; transaction is over
//
// Inputs are accepted only when `accept` = ST_IDLE and no beverage pulse is
// on an output. The beverage pulse is registered in bevDispenser, so the FSM
// is still in ST_IDLE for the clock in which the pulse is high. Without the
// ~sold term a second selection in that clock would get a second beverage and
// a coin in that clock would be counted and then cleared.
//
// Coins that cannot be accepted are never lost: each one produces a
// one-clock (20-unit) pulse on `coinReject`, the signal an imaginary coin
// return gate uses to send the coin straight back to the user. A coin is
// rejected when
//   - the machine is busy (sale just made, change/refund being returned, or
//     the clear clock); `busy` is high during this time,
//   - a beverage selection is accepted in the same clock (the price check
//     uses the balance before that clock, so the coin would not be included
//     in the change), or
//   - the balance is too high to add a quarter without overflowing the 10-bit
//     money counter (balance > 998 cents).
//
// CLOCK ASSUMPTION: the design runs from a 20-unit clock (period = 20 time
// units). Every input pulse (20 units) is then seen on exactly one rising
// edge, and every output pulse (beverage, coin, coinReject) is one clock =
// 20 units wide. main_tb.v checks the clock period and the width of every
// output pulse.
`ifndef MAIN_V
`define MAIN_V
`include "coinCounter.v"
`include "bevDispenser.v"
`include "chgDispenser.v"
`timescale 1ns/1ns
`default_nettype none

module main (
    input  wire clk,
    input  wire rst,
    input  wire inquarter,
    input  wire indime,
    input  wire innickel,
    input  wire inbev1,
    input  wire inbev2,
    input  wire inbev3,
    input  wire cancel,
    output wire outquarter,
    output wire outdime,
    output wire outnickel,
    output wire outbev1,
    output wire outbev2,
    output wire outbev3,
    output wire busy,         // extra: high while inputs are not accepted
    output reg  coinReject    // extra: 20-unit pulse = return the coin just inserted
);
    localparam [1:0] ST_IDLE   = 2'd0,
                     ST_PAYOUT = 2'd1,
                     ST_CLEAR  = 2'd2;

    // Largest balance that still has room for a quarter in the 10-bit count.
    localparam [9:0] COIN_ROOM_LIMIT = 10'd998;   // 1023 - 25

    reg  [1:0] state, nextState;
    reg        refund, nextRefund;     // 1 = cancel refund, 0 = change after sale
    reg        startChg;               // one-clock start pulse for chgDispenser
    reg  [2:0] coinPrev;               // {quarter, dime, nickel} last clock
    reg  [2:0] selPrev;                // {bev1, bev2, bev3} last clock
    reg        cancelPrev;

    wire [9:0] monCount, bevChange;
    wire       payoutDone;

    // ------------------------------------------------------------------
    // Input qualification
    // ------------------------------------------------------------------
    wire       idle      = (state == ST_IDLE);
    wire       sold      = outbev1 | outbev2 | outbev3;
    wire       accept    = idle & ~sold;
    assign     busy      = ~accept;

    wire [2:0] coinLine  = {inquarter, indime, innickel};
    wire [2:0] selLine   = {inbev1, inbev2, inbev3};
    wire [2:0] coinEdge  = coinLine & ~coinPrev;      // new coin this clock
    wire [2:0] selEdge   = selLine  & ~selPrev;       // new selection this clock
    wire       cancelHit = cancel & ~cancelPrev & accept;

    // A cancel in the same clock as a selection wins.
    wire [2:0] selTake   = selEdge & {3{accept & ~cancel}};
    wire       coinRoom  = (monCount <= COIN_ROOM_LIMIT);
    wire       coinOk    = accept & ~(|selTake) & coinRoom;
    wire [2:0] coinTake  = coinEdge & {3{coinOk}};
    wire       coinBad   = (|coinEdge) & ~coinOk;

    // ------------------------------------------------------------------
    // Submodules
    // ------------------------------------------------------------------
    coinCounter u_coins (
        .clk(clk), .reset(rst | (state == ST_CLEAR)),
        .inquarter(coinTake[2]), .indime(coinTake[1]), .innickel(coinTake[0]),
        .monCount(monCount)
    );

    bevDispenser u_bev (
        .clk(clk), .reset(rst | (state == ST_CLEAR)), .money(monCount),
        .inbev1(selTake[2]), .inbev2(selTake[1]), .inbev3(selTake[0]),
        .outbev1(outbev1), .outbev2(outbev2), .outbev3(outbev3),
        .change(bevChange)
    );

    // Refund returns everything inserted; otherwise return the sale's change.
    chgDispenser u_chg (
        .clk(clk), .reset(rst), .start(startChg),
        .change(refund ? monCount : bevChange),
        .outquarter(outquarter), .outdime(outdime), .outnickel(outnickel),
        .done(payoutDone)
    );

    // ------------------------------------------------------------------
    // Controller FSM
    // ------------------------------------------------------------------
    always @(*) begin
        nextState  = state;
        nextRefund = refund;
        case (state)
            ST_IDLE: begin
                if (sold) begin
                    nextState = ST_PAYOUT; nextRefund = 1'b0;
                end else if (cancelHit) begin
                    nextState = ST_PAYOUT; nextRefund = 1'b1;
                end
            end
            ST_PAYOUT: if (payoutDone) nextState = ST_CLEAR;
            ST_CLEAR:  nextState = ST_IDLE;
            default:   nextState = ST_IDLE;
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            state      <= ST_IDLE;
            refund     <= 1'b0;
            startChg   <= 1'b0;
            coinPrev   <= 3'b000;
            selPrev    <= 3'b000;
            cancelPrev <= 1'b0;
            coinReject <= 1'b0;
        end else begin
            state      <= nextState;
            refund     <= nextRefund;
            startChg   <= (state == ST_IDLE) && (nextState == ST_PAYOUT);
            coinPrev   <= coinLine;
            selPrev    <= selLine;
            cancelPrev <= cancel;
            coinReject <= coinBad;
        end
    end
endmodule

`default_nettype wire
`endif
