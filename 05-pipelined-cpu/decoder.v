/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : decoder.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026
// Purpose : Instruction decoder (ID stage). Splits the 49-bit instruction
//           into its fields and produces every control signal the datapath
//           needs (see datapath.pdf). Purely combinational.
//
// Inputs
//   instr[48:0] - instruction from the IF/ID pipeline register
//
// Field outputs
//   opcode, mode, src, dst  - instruction fields (defines.v)
//   rt                      - third register operand = literal[4:0]
//   imm                     - 32-bit literal (immediate value, RAM address,
//                             or branch target)
//
// Control outputs
//   regWrite    - write the result into register dst in WB
//   aluOp       - opcode sent to the ALU (0 = ALU does nothing, no flags)
//   aSel        - A-operand mux: 0 = register src, 1 = immediate
//   bSel        - B-operand mux: 0 = register rt,  1 = immediate
//   memRead     - read RAM[imm] in EX (load direct)
//   memWrite    - write register src to RAM[imm] in EX (store direct)
//   wbSel       - write-back mux: 0 = ALU result, 1 = RAM data
//   isBranch    - instruction is a branch
//   brCond      - branch condition: BR_Z, BR_NZ or BR_ALWAYS
//   brRegTarget - branch target: 0 = imm, 1 = value of register src
//   useA, useB  - the instruction reads register src / rt (used by the
//                 hazard unit so it only forwards operands that are used)
//
// Instruction behavior (flags follow the Project 3 ALU)
//   LD  #imm   rd = imm                     no flags
//   LD  $addr  rd = RAM[addr]               no flags
//   LD  rs     rd = rs                      no flags
//   ST  $addr  RAM[addr] = rs               no flags
//   ADD/SUB/AND/OR/XOR/SL/SR rd = rs op (rt or #imm)   flags per ALU
//   NOT rs     rd = ~rs  (NOT #imm: rd = ~imm)         Z
//   BZ / BNZ / BRA  #target (or register target)       no flags
//   Any other opcode: no operation.
//
// RAM addresses use the low 7 bits of the literal (128 locations), so
// $200 in the example listing addresses RAM location 0x200 % 128 = 0.
// ============================================================================

// Include guard: cpu.v pulls this file in with `include "decoder.v". The guard
// keeps the module from being defined twice.
`ifndef DECODER_V
`define DECODER_V

`include "defines.v"

`timescale 1ns/1ps
`default_nettype none

module decoder (
    input  wire [`INSTR_W-1:0]    instr,

    // fields
    output wire [4:0]             opcode,
    output wire [1:0]             mode,
    output wire [4:0]             src,
    output wire [4:0]             dst,
    output wire [4:0]             rt,
    output wire [`WORD_W-1:0]     imm,

    // control signals
    output reg                    regWrite,
    output reg  [4:0]             aluOp,
    output reg                    aSel,
    output reg                    bSel,
    output reg                    memRead,
    output reg                    memWrite,
    output reg                    wbSel,
    output reg                    isBranch,
    output reg  [1:0]             brCond,
    output reg                    brRegTarget,
    output reg                    useA,
    output reg                    useB
);
    // ------------------------------------------------------------------
    // Field extraction
    // ------------------------------------------------------------------
    assign opcode = instr[`F_OPCODE];
    assign mode   = instr[`F_MODE];
    assign src    = instr[`F_SRC];
    assign dst    = instr[`F_DST];
    assign imm    = instr[`F_LITERAL];
    assign rt     = imm[`F_RT];

    // ------------------------------------------------------------------
    // Control unit: one case per opcode, addressing mode inside.
    // Every signal is set to its "do nothing" value first, so an unused
    // opcode is a no-operation and no latches are inferred.
    // ------------------------------------------------------------------
    always @(*) begin
        regWrite    = 1'b0;
        aluOp       = `OP_NOP;
        aSel        = 1'b0;
        bSel        = 1'b0;
        memRead     = 1'b0;
        memWrite    = 1'b0;
        wbSel       = 1'b0;
        isBranch    = 1'b0;
        brCond      = `BR_ALWAYS;
        brRegTarget = 1'b0;
        useA        = 1'b0;
        useB        = 1'b0;

        case (opcode)
            // ---------------------------------------------------- LD
            `OP_LD: begin
                regWrite = 1'b1;
                if (mode == `MODE_DIR) begin
                    // rd = RAM[imm]: data comes from the RAM bus
                    memRead = 1'b1;
                    wbSel   = 1'b1;
                end else if (mode == `MODE_REG) begin
                    // rd = rs: ALU passes A through (LD opcode, no flags)
                    aluOp = `OP_LD;
                    useA  = 1'b1;
                end else begin
                    // rd = imm: ALU passes the immediate through
                    aluOp = `OP_LD;
                    aSel  = 1'b1;
                end
            end

            // ---------------------------------------------------- ST
            `OP_ST: begin
                // RAM[imm] = rs (direct). Register mode has no address,
                // so it is treated as no operation.
                if (mode != `MODE_REG) begin
                    memWrite = 1'b1;
                    useA     = 1'b1;
                end
            end

            // --------------------------------- two-operand ALU instructions
            `OP_ADD, `OP_SUB, `OP_AND, `OP_OR, `OP_XOR, `OP_SL, `OP_SR: begin
                regWrite = 1'b1;
                aluOp    = opcode;
                useA     = 1'b1;               // A = rs
                if (mode == `MODE_REG) begin
                    useB = 1'b1;               // B = rt
                end else begin
                    bSel = 1'b1;               // B = immediate
                end
            end

            // ---------------------------------------------------- NOT
            `OP_NOT: begin
                regWrite = 1'b1;
                aluOp    = `OP_NOT;
                if (mode == `MODE_REG) begin
                    useA = 1'b1;               // rd = ~rs
                end else begin
                    aSel = 1'b1;               // rd = ~imm
                end
            end

            // ---------------------------------------------------- branches
            `OP_BZ, `OP_BNZ, `OP_BRA: begin
                isBranch = 1'b1;
                if (opcode == `OP_BZ)       brCond = `BR_Z;
                else if (opcode == `OP_BNZ) brCond = `BR_NZ;
                else                        brCond = `BR_ALWAYS;
                if (mode == `MODE_REG) begin
                    brRegTarget = 1'b1;        // target = value of rs
                    useA        = 1'b1;
                end
            end

            default: begin
                // no operation (all signals keep their defaults)
            end
        endcase
    end

endmodule

`default_nettype wire

`endif // DECODER_V
