/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : cpu.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026
// Purpose : 4-stage pipelined CPU. Merges Projects 2-4: register file
//           (Project 2), ALU (Project 3), plus the instruction decoder and
//           hazard unit; the ROM and RAM (Project 4) sit outside the CPU on
//           the testbench "motherboard" (see cpu_tb.v and datapath.pdf).
//
// Ports (match the project figure)
//   clk, rst                  clock and active-high synchronous reset
//   ROMaddr[5:0]   out        program counter -> ROM address
//   ROMdata[48:0]  in         instruction from the ROM
//   ROMrst         out        reset passed on to the ROM (loads the program)
//   RAMaddr[6:0]   out        RAM address
//   CS_n, OE_n, WR_n out      RAM chip select / output enable / write
//                             (all active low, as in Project 4)
//   data[31:0]     inout      32-bit bidirectional RAM data bus
//
// Pipeline stages and registers
//   IF : PC drives the ROM; the instruction is latched into IF/ID.
//   ID : decoder + register file read (+ forwarding from WB); operands and
//        control signals are latched into ID/EX.
//   EX : ALU, RAM access (load/store address = literal), branch decision;
//        result latched into EX/WB.
//   WB : result written into the register file (rising clock edge).
//
// Memory access in EX
//   LD/ST only use direct addressing, so the RAM address is in the
//   instruction and is known in EX without any address arithmetic. The RAM
//   is asynchronous:
//     load : CS_n = 0, OE_n = 0 during EX; the RAM drives the bus and the
//            word is latched into EX/WB at the next rising edge.
//     store: CS_n = 0, the CPU drives the bus during EX, and
//            WR_n = ~(store & ~clk), so WR_n falls in the middle of the EX
//            cycle (when clk falls), with address and data already stable,
//            and the RAM latches the word on that falling edge.
//
// Hazards (see hazardUnit.v)
//   data   : forwarding from EX/WB into ID and into EX (no stalls needed)
//   control: branches resolve in EX; a taken branch flushes IF and ID
//
// Condition codes
//   The Project 3 ALU keeps Z, N, C, V in its status register, updated at
//   the end of EX by the instructions that affect them. A branch in EX reads
//   Z, which by then holds the result of the previous flag-setting
//   instruction ("branch on the result of the last operation").
//   Bubbles, loads, stores and branches send ALU opcode 0 or LD, which do
//   not change any flag.
// ============================================================================

// Include guard: cpu_tb.v pulls this file in with `include "cpu.v". The guard
// keeps the module from being defined twice.
`ifndef CPU_V
`define CPU_V

`include "defines.v"
`include "alu.v"
`include "registerFile.v"
`include "decoder.v"
`include "hazardUnit.v"

`timescale 1ns/1ps
`default_nettype none

module cpu (
    input  wire                     clk,
    input  wire                     rst,

    // ROM interface
    output wire [`ROM_ADDR_W-1:0]   ROMaddr,
    input  wire [`INSTR_W-1:0]      ROMdata,
    output wire                     ROMrst,

    // RAM interface
    output wire [`RAM_ADDR_W-1:0]   RAMaddr,
    output wire                     CS_n,
    output wire                     OE_n,
    output wire                     WR_n,
    inout  wire [`WORD_W-1:0]       data
);
    localparam [`INSTR_W-1:0] NOP_INSTR = {`INSTR_W{1'b0}};
    localparam [`WORD_W-1:0]  ZERO_WORD = {`WORD_W{1'b0}};
    localparam [`WORD_W-1:0]  HIGH_Z    = {`WORD_W{1'bz}};

    // ======================================================================
    // Pipeline registers
    // ======================================================================
    // IF stage
    reg  [`ROM_ADDR_W-1:0] pc;

    // IF/ID
    reg  [`INSTR_W-1:0]    ifid_instr;
    reg  [`ROM_ADDR_W-1:0] ifid_pc;
    reg                    ifid_valid;     // 0 = bubble

    // ID/EX
    reg  [`INSTR_W-1:0]    idex_instr;     // kept for tracing / waveforms
    reg  [`ROM_ADDR_W-1:0] idex_pc;
    reg                    idex_valid;
    reg  [`WORD_W-1:0]     idex_valA;      // register src value (after ID forward)
    reg  [`WORD_W-1:0]     idex_valB;      // register rt value  (after ID forward)
    reg  [`WORD_W-1:0]     idex_imm;
    reg  [4:0]             idex_src, idex_rt, idex_rd;
    reg                    idex_useA, idex_useB;
    reg                    idex_regWrite;
    reg  [4:0]             idex_aluOp;
    reg                    idex_aSel, idex_bSel;
    reg                    idex_memRead, idex_memWrite, idex_wbSel;
    reg                    idex_isBranch, idex_brRegTarget;
    reg  [1:0]             idex_brCond;

    // EX/WB
    reg  [`INSTR_W-1:0]    exwb_instr;     // kept for tracing / waveforms
    reg  [`ROM_ADDR_W-1:0] exwb_pc;
    reg                    exwb_valid;
    reg  [`WORD_W-1:0]     exwb_result;
    reg  [4:0]             exwb_rd;
    reg                    exwb_regWrite;

    // ======================================================================
    // IF stage
    // ======================================================================
    wire                   branchTaken;
    wire [`ROM_ADDR_W-1:0] branchTarget;
    wire                   flush;

    assign ROMaddr = pc;
    assign ROMrst  = rst;

    // ======================================================================
    // ID stage: decoder, register file read, forwarding from WB
    // ======================================================================
    wire [4:0]          id_opcode, id_src, id_dst, id_rt;
    wire [1:0]          id_mode;
    wire [`WORD_W-1:0]  id_imm;
    wire                id_regWrite, id_aSel, id_bSel, id_memRead, id_memWrite;
    wire                id_wbSel, id_isBranch, id_brRegTarget, id_useA, id_useB;
    wire [4:0]          id_aluOp;
    wire [1:0]          id_brCond;

    decoder u_decoder (
        .instr(ifid_instr),
        .opcode(id_opcode), .mode(id_mode), .src(id_src), .dst(id_dst),
        .rt(id_rt), .imm(id_imm),
        .regWrite(id_regWrite), .aluOp(id_aluOp), .aSel(id_aSel), .bSel(id_bSel),
        .memRead(id_memRead), .memWrite(id_memWrite), .wbSel(id_wbSel),
        .isBranch(id_isBranch), .brCond(id_brCond), .brRegTarget(id_brRegTarget),
        .useA(id_useA), .useB(id_useB)
    );

    // Register file (Project 2): read ports A (src) and B (rt) in ID,
    // write port D in WB.
    wire [`WORD_W-1:0] rf_busA, rf_busB;

    registerFile u_regfile (
        .clk(clk), .rst(rst),
        .RL(exwb_regWrite), .DA(exwb_rd), .D(exwb_result),
        .AA(id_src), .BA(id_rt),
        .busA(rf_busA), .busB(rf_busB)
    );

    // Hazard unit
    wire fwdA_ID, fwdB_ID, fwdA_EX, fwdB_EX;

    hazardUnit u_hazard (
        .id_src(id_src), .id_rt(id_rt), .id_useA(id_useA), .id_useB(id_useB),
        .ex_src(idex_src), .ex_rt(idex_rt), .ex_useA(idex_useA), .ex_useB(idex_useB),
        .wb_rd(exwb_rd), .wb_regWrite(exwb_regWrite),
        .branchTaken(branchTaken),
        .fwdA_ID(fwdA_ID), .fwdB_ID(fwdB_ID), .fwdA_EX(fwdA_EX), .fwdB_EX(fwdB_EX),
        .flush(flush)
    );

    // Distance-2 forwarding mux (ID): register file or WB result.
    wire [`WORD_W-1:0] id_valA = fwdA_ID ? exwb_result : rf_busA;
    wire [`WORD_W-1:0] id_valB = fwdB_ID ? exwb_result : rf_busB;

    // ======================================================================
    // EX stage: forwarding, operand muxes, ALU, RAM, branch decision
    // ======================================================================
    // Distance-1 forwarding mux (EX): ID/EX value or WB result.
    wire [`WORD_W-1:0] ex_regA = fwdA_EX ? exwb_result : idex_valA;
    wire [`WORD_W-1:0] ex_regB = fwdB_EX ? exwb_result : idex_valB;

    // Operand muxes: register or immediate.
    wire [`WORD_W-1:0] aluA = idex_aSel ? idex_imm : ex_regA;
    wire [`WORD_W-1:0] aluB = idex_bSel ? idex_imm : ex_regB;

    // ALU (Project 3) with its Z/N/C/V status register.
    wire [`WORD_W-1:0] aluResult;
    wire               flagZ, flagN, flagC, flagV;

    alu u_alu (
        .clk(clk), .rst(rst), .opcode(idex_aluOp),
        .busA(aluA), .busB(aluB),
        .result(aluResult), .Z(flagZ), .N(flagN), .C(flagC), .V(flagV)
    );

    // RAM control (all active low). Address = literal (direct addressing).
    assign RAMaddr = idex_imm[`RAM_ADDR_W-1:0];
    assign CS_n    = ~(idex_memRead | idex_memWrite);
    assign OE_n    = ~idex_memRead;
    assign WR_n    = ~(idex_memWrite & ~clk);       // falls mid-cycle
    assign data    = idex_memWrite ? ex_regA : HIGH_Z;  // CPU drives only for ST

    // Write-back value: RAM word for loads, ALU result otherwise.
    wire [`WORD_W-1:0] ex_result = idex_wbSel ? data : aluResult;

    // Branch decision (uses Z from the previous flag-setting instruction).
    reg brCondMet;
    always @(*) begin
        case (idex_brCond)
            `BR_Z:      brCondMet = flagZ;
            `BR_NZ:     brCondMet = ~flagZ;
            `BR_ALWAYS: brCondMet = 1'b1;
            default:    brCondMet = 1'b0;
        endcase
    end

    assign branchTaken  = idex_isBranch && brCondMet;
    assign branchTarget = idex_brRegTarget ? ex_regA[`ROM_ADDR_W-1:0]
                                           : idex_imm[`ROM_ADDR_W-1:0];

    // ======================================================================
    // Pipeline register updates (rising clock edge)
    // ======================================================================
    always @(posedge clk) begin
        if (rst) begin
            pc            <= {`ROM_ADDR_W{1'b0}};
            // IF/ID bubble
            ifid_instr    <= NOP_INSTR;
            ifid_pc       <= {`ROM_ADDR_W{1'b0}};
            ifid_valid    <= 1'b0;
            // ID/EX bubble
            idex_instr    <= NOP_INSTR;
            idex_pc       <= {`ROM_ADDR_W{1'b0}};
            idex_valid    <= 1'b0;
            idex_valA     <= ZERO_WORD;
            idex_valB     <= ZERO_WORD;
            idex_imm      <= ZERO_WORD;
            idex_src      <= 5'd0;
            idex_rt       <= 5'd0;
            idex_rd       <= 5'd0;
            idex_useA     <= 1'b0;
            idex_useB     <= 1'b0;
            idex_regWrite <= 1'b0;
            idex_aluOp    <= `OP_NOP;
            idex_aSel     <= 1'b0;
            idex_bSel     <= 1'b0;
            idex_memRead  <= 1'b0;
            idex_memWrite <= 1'b0;
            idex_wbSel    <= 1'b0;
            idex_isBranch <= 1'b0;
            idex_brRegTarget <= 1'b0;
            idex_brCond   <= `BR_ALWAYS;
            // EX/WB bubble
            exwb_instr    <= NOP_INSTR;
            exwb_pc       <= {`ROM_ADDR_W{1'b0}};
            exwb_valid    <= 1'b0;
            exwb_result   <= ZERO_WORD;
            exwb_rd       <= 5'd0;
            exwb_regWrite <= 1'b0;
        end else begin
            // ---------------- IF: next PC and IF/ID ----------------
            pc <= flush ? branchTarget : pc + 1'b1;

            if (flush) begin                       // wrong-path instruction
                ifid_instr <= NOP_INSTR;
                ifid_valid <= 1'b0;
            end else begin
                ifid_instr <= ROMdata;
                ifid_valid <= 1'b1;
            end
            ifid_pc <= pc;

            // ---------------- ID -> ID/EX ----------------
            idex_pc   <= ifid_pc;
            idex_valA <= id_valA;
            idex_valB <= id_valB;
            idex_imm  <= id_imm;
            idex_src  <= id_src;
            idex_rt   <= id_rt;
            idex_rd   <= id_dst;
            if (flush) begin                       // wrong-path instruction
                idex_instr       <= NOP_INSTR;
                idex_valid       <= 1'b0;
                idex_useA        <= 1'b0;
                idex_useB        <= 1'b0;
                idex_regWrite    <= 1'b0;
                idex_aluOp       <= `OP_NOP;
                idex_aSel        <= 1'b0;
                idex_bSel        <= 1'b0;
                idex_memRead     <= 1'b0;
                idex_memWrite    <= 1'b0;
                idex_wbSel       <= 1'b0;
                idex_isBranch    <= 1'b0;
                idex_brRegTarget <= 1'b0;
                idex_brCond      <= `BR_ALWAYS;
            end else begin
                idex_instr       <= ifid_instr;
                idex_valid       <= ifid_valid;
                idex_useA        <= id_useA;
                idex_useB        <= id_useB;
                idex_regWrite    <= id_regWrite;
                idex_aluOp       <= id_aluOp;
                idex_aSel        <= id_aSel;
                idex_bSel        <= id_bSel;
                idex_memRead     <= id_memRead;
                idex_memWrite    <= id_memWrite;
                idex_wbSel       <= id_wbSel;
                idex_isBranch    <= id_isBranch;
                idex_brRegTarget <= id_brRegTarget;
                idex_brCond      <= id_brCond;
            end

            // ---------------- EX -> EX/WB ----------------
            exwb_instr    <= idex_instr;
            exwb_pc       <= idex_pc;
            exwb_valid    <= idex_valid;
            exwb_result   <= ex_result;
            exwb_rd       <= idex_rd;
            exwb_regWrite <= idex_regWrite;
        end
    end

endmodule

`default_nettype wire

`endif // CPU_V
