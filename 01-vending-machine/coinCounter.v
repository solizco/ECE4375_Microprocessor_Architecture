// File   : coinCounter.v
// Author : Nicholas Soliz
// Course : ECE4375/5375 Microprocessor Architecture - Project 1
// Date   : October 2026
//
// coinCounter - running total of inserted money in cents.
// Coin lines carry 20-unit active-high pulses. A clk port is added to the
// suggested interface so every register is clocked by one clock
// (synthesizable); a rising edge on a coin line adds that coin once.
//
// CLOCK ASSUMPTION: the design is meant to run from a 20-unit clock
// (period = 20 time units). A 20-unit input pulse is then sampled on exactly
// one rising edge. The rising-edge detector also makes the count correct for
// any faster clock, because a longer pulse still has only one rising edge.
`ifndef COINCOUNTER_V
`define COINCOUNTER_V
`timescale 1ns/1ns
`default_nettype none

module coinCounter (
    input  wire       clk,
    input  wire       reset,
    input  wire       inquarter,
    input  wire       indime,
    input  wire       innickel,
    output reg  [9:0] monCount
);
    localparam [9:0] MAX_COUNT     = 10'd1023;
    localparam [9:0] QUARTER_CENTS = 10'd25;
    localparam [9:0] DIME_CENTS    = 10'd10;
    localparam [9:0] NICKEL_CENTS  = 10'd5;

    reg  [2:0] prevCoins;
    wire [2:0] coins    = {inquarter, indime, innickel};
    wire [2:0] newCoin  = coins & ~prevCoins;     // one-clock rising-edge flags
    reg  [9:0] coinValue;

    // Value of the coin that just arrived (0 if none).
    always @(*) begin
        case (newCoin)
            3'b100:  coinValue = QUARTER_CENTS;
            3'b010:  coinValue = DIME_CENTS;
            3'b001:  coinValue = NICKEL_CENTS;
            default: coinValue = 10'd0;           // no coin (or illegal overlap)
        endcase
    end

    always @(posedge clk) begin
        if (reset) begin
            monCount  <= 10'd0;
            prevCoins <= 3'b000;
        end else begin
            prevCoins <= coins;
            if (coinValue != 10'd0 && monCount <= MAX_COUNT - coinValue)
                monCount <= monCount + coinValue; // coin that would overflow is ignored
        end
    end
endmodule

`default_nettype wire
`endif
