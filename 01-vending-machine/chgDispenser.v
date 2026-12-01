// File   : chgDispenser.v
// Author : Nicholas Soliz
// Course : ECE4375/5375 Microprocessor Architecture - Project 1
// Date   : October 2026
//
// chgDispenser - pays out `change` cents one coin at a time, largest coin
// first. Two-process FSM: one block computes the next state, one registers.
// Every coin is a one-clock (20-unit) pulse followed by a one-clock gap, so
// only one coin is ever released at a time.
//
// Handshake: a one-clock pulse on `start` while the module is idle loads the
// amount on `change` (sampled on that clock edge). When the last coin has
// been released, `done` is high for one clock and the module returns to idle,
// ready for the next `start`. `reset` only initializes the module.
//
// CLOCK ASSUMPTION: coin pulses are one clock wide, which is 20 units because
// the design runs from a 20-unit clock (period = 20).
`ifndef CHGDISPENSER_V
`define CHGDISPENSER_V
`timescale 1ns/1ns
`default_nettype none

module chgDispenser (
    input  wire       clk,
    input  wire       reset,
    input  wire       start,
    input  wire [9:0] change,
    output reg        outquarter,
    output reg        outdime,
    output reg        outnickel,
    output wire       done
);
    // One-hot state encoding
    localparam [3:0] S_IDLE  = 4'b0001,   // waiting for start
                     S_COIN  = 4'b0010,   // pick and drive one coin pulse
                     S_SPACE = 4'b0100,   // low clock between coins
                     S_DONE  = 4'b1000;   // one-clock "finished" flag

    localparam [9:0] QUARTER_CENTS = 10'd25;
    localparam [9:0] DIME_CENTS    = 10'd10;
    localparam [9:0] NICKEL_CENTS  = 10'd5;

    localparam [2:0] COIN_NONE    = 3'b000,  // {quarter, dime, nickel}
                     COIN_QUARTER = 3'b100,
                     COIN_DIME    = 3'b010,
                     COIN_NICKEL  = 3'b001;

    reg [3:0] state, nextState;
    reg [9:0] owed, nextOwed;
    reg [2:0] coinOut, nextCoinOut;

    assign done = (state == S_DONE);

    // Next-state logic
    always @(*) begin
        nextState   = state;
        nextOwed    = owed;
        nextCoinOut = COIN_NONE;
        case (state)
            S_IDLE: begin
                if (start) begin
                    nextOwed  = change;
                    nextState = S_COIN;
                end
            end
            S_COIN: begin
                if (owed >= QUARTER_CENTS) begin
                    nextCoinOut = COIN_QUARTER; nextOwed = owed - QUARTER_CENTS; nextState = S_SPACE;
                end else if (owed >= DIME_CENTS) begin
                    nextCoinOut = COIN_DIME;    nextOwed = owed - DIME_CENTS;    nextState = S_SPACE;
                end else if (owed >= NICKEL_CENTS) begin
                    nextCoinOut = COIN_NICKEL;  nextOwed = owed - NICKEL_CENTS;  nextState = S_SPACE;
                end else begin
                    nextState = S_DONE;          // nothing (or < 5 cents) left
                end
            end
            S_SPACE: nextState = S_COIN;
            S_DONE:  nextState = S_IDLE;
            default: nextState = S_IDLE;
        endcase
    end

    // State registers
    always @(posedge clk) begin
        if (reset) begin
            state   <= S_IDLE;
            owed    <= 10'd0;
            coinOut <= COIN_NONE;
        end else begin
            state   <= nextState;
            owed    <= nextOwed;
            coinOut <= nextCoinOut;
        end
    end

    always @(*) {outquarter, outdime, outnickel} = coinOut;
endmodule

`default_nettype wire
`endif
