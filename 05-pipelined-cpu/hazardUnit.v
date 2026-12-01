/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : hazardUnit.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026
// Purpose : Hazard detection unit. Detects data hazards (an instruction
//           reads a register that an older instruction has not written back
//           yet) and control hazards (a taken branch), and tells the
//           datapath how to handle them. Purely combinational.
//
// Pipeline (4 stages): IF -> ID -> EX -> WB
//   The register file is written at the end of WB. Results of every
//   instruction, ALU or load, are in the EX/WB pipeline register during WB
//   (loads read the RAM in EX because the address is in the instruction).
//
// DATA HAZARDS: handled by forwarding the EX/WB result, never by stalling.
//   Distance 1 (producer in WB while the consumer is in EX):
//     the consumer read a stale register value in ID one cycle earlier.
//     -> fwdA_EX / fwdB_EX: EX uses the EX/WB result instead.
//   Distance 2 (producer in WB while the consumer is in ID):
//     the register file is written at the end of this same cycle, so the
//     value read in ID is still the old one.
//     -> fwdA_ID / fwdB_ID: ID uses the EX/WB result instead.
//   Distance 3 or more: the register file already holds the new value.
//   A load is no different from an ALU instruction here, because its data
//   is also in EX/WB during WB, so a load followed immediately by a use
//   needs no stall.
//   If two older instructions both write the register, the EX forward
//   (newer) replaces the value the ID forward (older) put in the pipeline.
//
// CONTROL HAZARDS: a branch is resolved in EX (it needs the flags of the
//   instruction before it). When it is taken, the two instructions fetched
//   after it (now in IF and ID) are on the wrong path:
//     -> flush: both are turned into bubbles (no register write, no RAM
//        write, no flag change) and the PC is loaded with the target.
// ============================================================================

// Include guard: cpu.v pulls this file in with `include "hazardUnit.v". The
// guard keeps the module from being defined twice.
`ifndef HAZARDUNIT_V
`define HAZARDUNIT_V

`timescale 1ns/1ps
`default_nettype none

module hazardUnit (
    // instruction in ID: registers it reads
    input  wire [4:0] id_src,
    input  wire [4:0] id_rt,
    input  wire       id_useA,
    input  wire       id_useB,

    // instruction in EX: registers it reads
    input  wire [4:0] ex_src,
    input  wire [4:0] ex_rt,
    input  wire       ex_useA,
    input  wire       ex_useB,

    // instruction in WB (EX/WB register): register it writes
    input  wire [4:0] wb_rd,
    input  wire       wb_regWrite,

    // branch outcome from EX
    input  wire       branchTaken,

    // forwarding selects (1 = use the EX/WB result)
    output wire       fwdA_ID,
    output wire       fwdB_ID,
    output wire       fwdA_EX,
    output wire       fwdB_EX,

    // control hazard: turn the instructions in IF and ID into bubbles
    output wire       flush
);
    // Data hazard, distance 2: ID reads what WB is about to write.
    assign fwdA_ID = wb_regWrite && id_useA && (wb_rd == id_src);
    assign fwdB_ID = wb_regWrite && id_useB && (wb_rd == id_rt);

    // Data hazard, distance 1: EX reads what WB is about to write.
    assign fwdA_EX = wb_regWrite && ex_useA && (wb_rd == ex_src);
    assign fwdB_EX = wb_regWrite && ex_useB && (wb_rd == ex_rt);

    // Control hazard: taken branch in EX.
    assign flush = branchTaken;

endmodule

`default_nettype wire

`endif // HAZARDUNIT_V
