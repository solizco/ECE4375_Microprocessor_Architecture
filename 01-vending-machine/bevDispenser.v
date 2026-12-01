// File   : bevDispenser.v
// Author : Nicholas Soliz
// Course : ECE4375/5375 Microprocessor Architecture - Project 1
// Date   : October 2026
//
// bevDispenser - releases a beverage with a single 20-unit (one clock) pulse
// when enough money is present, and outputs the change owed in cents.
// Prices: bev1 = 50 cents, bev2 = 75 cents, bev3 = 110 cents.
//
// CLOCK ASSUMPTION: outbev1..3 are high for exactly one clock. They are
// 20 units wide because the design runs from a 20-unit clock (period = 20).
// main_tb.v checks both the clock period and the width of every pulse.
`ifndef BEVDISPENSER_V
`define BEVDISPENSER_V
`timescale 1ns/1ns
`default_nettype none

module bevDispenser #(
    parameter [9:0] PRICE1 = 10'd50,
    parameter [9:0] PRICE2 = 10'd75,
    parameter [9:0] PRICE3 = 10'd110
) (
    input  wire       clk,
    input  wire       reset,
    input  wire [9:0] money,
    input  wire       inbev1,
    input  wire       inbev2,
    input  wire       inbev3,
    output reg        outbev1,
    output reg        outbev2,
    output reg        outbev3,
    output reg  [9:0] change
);
    localparam [2:0] GRANT_NONE = 3'b000,
                     GRANT_BEV1 = 3'b100,
                     GRANT_BEV2 = 3'b010,
                     GRANT_BEV3 = 3'b001;

    reg  [2:0] prevSel;
    wire [2:0] sel     = {inbev1, inbev2, inbev3};
    wire [2:0] request = sel & ~prevSel;          // rising edge of a selection

    // Combinational decision: which beverage (if any) to release and its price.
    reg  [2:0] grant;                             // one-hot {bev1, bev2, bev3}
    reg  [9:0] price;
    always @(*) begin
        grant = GRANT_NONE;
        price = 10'd0;
        if (request[2] && money >= PRICE1) begin
            grant = GRANT_BEV1; price = PRICE1;
        end else if (request[1] && money >= PRICE2) begin
            grant = GRANT_BEV2; price = PRICE2;
        end else if (request[0] && money >= PRICE3) begin
            grant = GRANT_BEV3; price = PRICE3;
        end
        // Not enough money: grant stays 0 and the money is kept.
    end

    // Registered outputs: grant lasts exactly one clock.
    always @(posedge clk) begin
        if (reset) begin
            prevSel <= 3'b000;
            {outbev1, outbev2, outbev3} <= GRANT_NONE;
            change  <= 10'd0;
        end else begin
            prevSel <= sel;
            {outbev1, outbev2, outbev3} <= grant;
            if (grant != GRANT_NONE)
                change <= money - price;
        end
    end
endmodule

`default_nettype wire
`endif
