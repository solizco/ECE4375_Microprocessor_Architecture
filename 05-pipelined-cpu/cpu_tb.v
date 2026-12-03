/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : cpu_tb.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026
// Purpose : Testbench = "motherboard" (project figure). It generates the
//           clock and reset and wires together the three chips:
//             CPU  (cpu.v: ALU, decoder, register file, hazard unit)
//             ROM  (rom.v: 64 x 49, holds the program)
//             RAM  (ram.v: 128 x 32, bidirectional 32-bit data bus)
//
// Run (Icarus Verilog, from this folder):
//   iverilog -o cpu.vvp cpu_tb.v
//   vvp cpu.vvp
// cpu_tb.v includes cpu.v, rom.v and ram.v, and cpu.v includes the rest, so
// only the testbench file needs to be compiled. Compiling all the .v files
// together also works because every file has an include guard.
// Waveforms are written to cpu.vcd (open with GTKWave).
//
// HOW THE CHECKING WORKS
//   The testbench contains a reference model of the instruction set (one
//   instruction at a time, no pipeline). Every time the CPU finishes an
//   instruction (it reaches the WB stage), the model executes the same
//   instruction from the same ROM and the testbench compares:
//     - the PC of the instruction (catches wrong branches and flushes)
//     - the register written and the value written (catches hazards)
//     - for stores, the word now in the RAM
//   Bubbles (flushed instructions) must never write. At the end of each
//   program the full register file and all 128 RAM words are compared.
//   This works for ANY program in the ROM, including one pasted into rom.v.
//   For the built-in test programs the final registers and RAM are also
//   compared with values computed separately (Python model of the ISA).
//   A bus monitor checks the RAM control protocol on every clock edge.
//
// TESTS
//   T1  Whatever program is in rom.v (paste a new one there to test it):
//       full trace printed, every instruction checked, final register table
//   T2  main.asm    every instruction and addressing mode, loop, branches
//   T3  hazard.asm  data hazards at every distance, load-use, store data
//   T4  branch.asm  flushed instructions (in IF and in ID) do not write
//                   registers, RAM or flags; branches do not change the
//                   flags; a store in WB is not forwarded; register-mode
//                   and back-to-back branches
//   T5  instListV3.asm (the professor's example listing)
//   T6  reset in the middle of a program clears the CPU; program reruns
//   T7  RAM bus protocol and store write pulses over all the tests above
// ============================================================================

// Pull in the three chips so this testbench compiles on its own.
`include "cpu.v"
`include "rom.v"
`include "ram.v"

`timescale 1ns/1ps

module cpu_tb;

    // ======================================================================
    // Motherboard wiring (project figure)
    // ======================================================================
    localparam integer CLK_PERIOD = 10;            // 10 ns clock

    reg                     clk = 1'b0;
    reg                     rst = 1'b0;

    wire [`ROM_ADDR_W-1:0]  ROMaddr;
    wire [`INSTR_W-1:0]     ROMdata;
    wire                    ROMrst;
    wire [`RAM_ADDR_W-1:0]  RAMaddr;
    wire                    CS_n, OE_n, WR_n;
    wire [`WORD_W-1:0]      data;                  // shared RAM data bus

    cpu u_cpu (
        .clk(clk), .rst(rst),
        .ROMaddr(ROMaddr), .ROMdata(ROMdata), .ROMrst(ROMrst),
        .RAMaddr(RAMaddr), .CS_n(CS_n), .OE_n(OE_n), .WR_n(WR_n), .data(data)
    );

    // The ROM is always selected (the figure has no ROM chip select line).
    rom u_rom (.CS_n(1'b0), .reset(ROMrst), .addr(ROMaddr), .data(ROMdata));

    ram u_ram (.CS_n(CS_n), .OE_n(OE_n), .WR_n(WR_n), .addr(RAMaddr), .data(data));

    always #(CLK_PERIOD/2) clk = ~clk;

    integer cycle = 0;                             // clock cycles since reset
    always @(posedge clk) cycle = rst ? 0 : cycle + 1;

    // ======================================================================
    // Counters
    // ======================================================================
    integer checks = 0, errors = 0, testErrors = 0;
    integer testsPassed = 0, testsFailed = 0;
    integer protoErrors = 0, protoChecks = 0;
    integer i;

    task begin_test(input [8*90-1:0] title);
        begin
            $display("");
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

    task fail(input [8*100-1:0] msg);
        begin
            errors = errors + 1;
            testErrors = testErrors + 1;
            if (testErrors <= 12)
                $display("    ERROR @cycle %0d: %0s", cycle, msg);
        end
    endtask

    // Value of register i inside the CPU (the Project 2 register file keeps
    // each register in its own generate block, g_reg[i].value).
    function [31:0] dutReg(input integer i);
        begin
            case (i)
                 0: dutReg = u_cpu.u_regfile.g_reg[0].value;
                 1: dutReg = u_cpu.u_regfile.g_reg[1].value;
                 2: dutReg = u_cpu.u_regfile.g_reg[2].value;
                 3: dutReg = u_cpu.u_regfile.g_reg[3].value;
                 4: dutReg = u_cpu.u_regfile.g_reg[4].value;
                 5: dutReg = u_cpu.u_regfile.g_reg[5].value;
                 6: dutReg = u_cpu.u_regfile.g_reg[6].value;
                 7: dutReg = u_cpu.u_regfile.g_reg[7].value;
                 8: dutReg = u_cpu.u_regfile.g_reg[8].value;
                 9: dutReg = u_cpu.u_regfile.g_reg[9].value;
                10: dutReg = u_cpu.u_regfile.g_reg[10].value;
                11: dutReg = u_cpu.u_regfile.g_reg[11].value;
                12: dutReg = u_cpu.u_regfile.g_reg[12].value;
                13: dutReg = u_cpu.u_regfile.g_reg[13].value;
                14: dutReg = u_cpu.u_regfile.g_reg[14].value;
                15: dutReg = u_cpu.u_regfile.g_reg[15].value;
                16: dutReg = u_cpu.u_regfile.g_reg[16].value;
                17: dutReg = u_cpu.u_regfile.g_reg[17].value;
                18: dutReg = u_cpu.u_regfile.g_reg[18].value;
                19: dutReg = u_cpu.u_regfile.g_reg[19].value;
                20: dutReg = u_cpu.u_regfile.g_reg[20].value;
                21: dutReg = u_cpu.u_regfile.g_reg[21].value;
                22: dutReg = u_cpu.u_regfile.g_reg[22].value;
                23: dutReg = u_cpu.u_regfile.g_reg[23].value;
                24: dutReg = u_cpu.u_regfile.g_reg[24].value;
                25: dutReg = u_cpu.u_regfile.g_reg[25].value;
                26: dutReg = u_cpu.u_regfile.g_reg[26].value;
                27: dutReg = u_cpu.u_regfile.g_reg[27].value;
                28: dutReg = u_cpu.u_regfile.g_reg[28].value;
                29: dutReg = u_cpu.u_regfile.g_reg[29].value;
                30: dutReg = u_cpu.u_regfile.g_reg[30].value;
                31: dutReg = u_cpu.u_regfile.g_reg[31].value;
                default: dutReg = 32'hxxxxxxxx;
            endcase
        end
    endfunction

    // ======================================================================
    // Disassembler (for the printed trace)
    // ======================================================================
    task print_instr(input [`INSTR_W-1:0] w);
        reg [4:0]  op, src, dst;
        reg [1:0]  md;
        reg [31:0] lit;
        begin
            op = w[`F_OPCODE]; md = w[`F_MODE]; src = w[`F_SRC]; dst = w[`F_DST];
            lit = w[`F_LITERAL];
            case (op)
                `OP_LD:  if (md == `MODE_IMM)      $write("ld   r%0d, #$%0h", dst, lit);
                         else if (md == `MODE_DIR) $write("ld   r%0d, $%0h", dst, lit);
                         else                      $write("ld   r%0d, r%0d", dst, src);
                `OP_ST:  $write("st   r%0d, $%0h", src, lit);
                `OP_NOT: if (md == `MODE_REG)      $write("not  r%0d, r%0d", dst, src);
                         else                      $write("not  r%0d, #$%0h", dst, lit);
                `OP_ADD, `OP_SUB, `OP_AND, `OP_OR, `OP_XOR, `OP_SL, `OP_SR: begin
                    case (op)
                        `OP_ADD: $write("add  ");  `OP_SUB: $write("sub  ");
                        `OP_AND: $write("and  ");  `OP_OR:  $write("or   ");
                        `OP_XOR: $write("xor  ");  `OP_SL:  $write("sl   ");
                        default: $write("sr   ");
                    endcase
                    if (md == `MODE_REG) $write("r%0d, r%0d, r%0d", dst, src, lit[4:0]);
                    else                 $write("r%0d, r%0d, #$%0h", dst, src, lit);
                end
                `OP_BZ, `OP_BNZ, `OP_BRA: begin
                    case (op)
                        `OP_BZ:  $write("bz   ");
                        `OP_BNZ: $write("bnz  ");
                        default: $write("bra  ");
                    endcase
                    if (md == `MODE_REG) $write("r%0d", src);
                    else                 $write("#%0d", lit[`ROM_ADDR_W-1:0]);
                end
                default: $write("nop  (opcode %h)", op);
            endcase
        end
    endtask

    // ======================================================================
    // Reference model of the instruction set (no pipeline)
    // ======================================================================
    reg [`WORD_W-1:0]     refR   [0:31];
    reg [`WORD_W-1:0]     refRam [0:`RAM_DEPTH-1];
    reg                   refZ;
    reg [`ROM_ADDR_W-1:0] refPC;
    reg                   checking = 1'b0;   // lockstep checker on/off
    reg                   verbose  = 1'b0;   // print every instruction
    integer               retired, stores, wrPulses;
    integer               selfLoops;         // times a branch-to-itself ran
    localparam integer    TRACE_LIMIT = 64;  // most instructions printed

    // Execute the next instruction in the model and compare it with the
    // instruction the CPU has in WB right now.
    task ref_step_and_compare;
        reg [`INSTR_W-1:0]    w;
        reg [4:0]             op, src, dst, rt;
        reg [1:0]             md;
        reg [31:0]            lit, a, b, val;
        reg                   wr, st, taken;
        reg [`RAM_ADDR_W-1:0] addr;
        reg [`ROM_ADDR_W-1:0] nextPC;
        begin
            w   = u_rom.DATA[refPC];
            op  = w[`F_OPCODE]; md = w[`F_MODE]; src = w[`F_SRC]; dst = w[`F_DST];
            lit = w[`F_LITERAL]; rt = lit[4:0];
            a   = refR[src];
            b   = (md == `MODE_REG) ? refR[rt] : lit;
            addr = lit[`RAM_ADDR_W-1:0];
            wr = 1'b0; st = 1'b0; taken = 1'b0; val = 32'd0;
            nextPC = refPC + 1'b1;

            case (op)
                `OP_LD: begin
                    wr = 1'b1;
                    if (md == `MODE_DIR)      val = refRam[addr];
                    else if (md == `MODE_REG) val = a;
                    else                      val = lit;
                end
                `OP_ST:  if (md != `MODE_REG) st = 1'b1;
                `OP_ADD: begin wr = 1'b1; val = a + b; end
                `OP_SUB: begin wr = 1'b1; val = a - b; end
                `OP_AND: begin wr = 1'b1; val = a & b; end
                `OP_OR:  begin wr = 1'b1; val = a | b; end
                `OP_XOR: begin wr = 1'b1; val = a ^ b; end
                `OP_NOT: begin wr = 1'b1; val = (md == `MODE_REG) ? ~a : ~lit; end
                `OP_SL:  begin wr = 1'b1; val = (b >= 32) ? 32'd0 : (a << b[4:0]); end
                `OP_SR:  begin wr = 1'b1; val = (b >= 32) ? 32'd0 : (a >> b[4:0]); end
                `OP_BZ:  taken = refZ;
                `OP_BNZ: taken = ~refZ;
                `OP_BRA: taken = 1'b1;
                default: ;                               // no operation
            endcase
            if (taken)
                nextPC = (md == `MODE_REG) ? a[`ROM_ADDR_W-1:0] : lit[`ROM_ADDR_W-1:0];

            // ---- compare with the CPU's WB stage ----
            checks = checks + 1;
            if (u_cpu.exwb_pc !== refPC || u_cpu.exwb_instr !== w)
                fail("wrong instruction completed (wrong branch or flush)");
            checks = checks + 1;
            if (wr) begin
                if (u_cpu.exwb_regWrite !== 1'b1 || u_cpu.exwb_rd !== dst ||
                    u_cpu.exwb_result !== val) begin
                    fail("wrong register write (data hazard?)");
                    if (testErrors <= 12)
                        $display("        PC %0d: CPU writes r%0d = %h (write=%b), expected r%0d = %h",
                                 refPC, u_cpu.exwb_rd, u_cpu.exwb_result,
                                 u_cpu.exwb_regWrite, dst, val);
                end
            end else if (u_cpu.exwb_regWrite !== 1'b0) begin
                fail("instruction that should not write a register did");
            end
            if (st) begin
                refRam[addr] = refR[src];
                stores = stores + 1;
                checks = checks + 1;
                if (u_ram.mem[addr] !== refR[src]) begin
                    fail("wrong word stored in RAM");
                    if (testErrors <= 12)
                        $display("        RAM[%0d] = %h, expected %h", addr, u_ram.mem[addr], refR[src]);
                end
            end

            // ---- trace ----
            // Programs usually end in a loop that runs forever. The trace
            // prints a branch to itself twice and at most TRACE_LIMIT
            // instructions in total; checking continues after that.
            if (taken && nextPC == refPC) selfLoops = selfLoops + 1;
            if (verbose && (selfLoops == 3 || (retired == TRACE_LIMIT && selfLoops < 3)))
                $display("    ...        (program keeps looping; every instruction is still checked)");
            if (verbose && selfLoops < 3 && retired < TRACE_LIMIT) begin
                $write("    cyc %3d  PC %2d  ", cycle, refPC);
                print_instr(w);
                if (wr)         $write("\t-> r%0d = %h", dst, val);
                else if (st)    $write("\t-> RAM[%0d] = %h", addr, refR[src]);
                else if (op == `OP_BZ || op == `OP_BNZ || op == `OP_BRA)
                                $write("\t-> %0s", taken ? "taken" : "not taken");
                $write("\n");
            end

            // ---- update the model ----
            if (wr) begin
                refR[dst] = val;
                if (op != `OP_LD) refZ = (val == 32'd0);   // LD does not touch flags
            end
            refPC   = nextPC;
            retired = retired + 1;
        end
    endtask

    // Lockstep checker: runs in the middle of every clock cycle.
    always @(negedge clk) begin
        if (checking && !rst) begin
            if (u_cpu.exwb_valid === 1'b1) begin
                ref_step_and_compare;
            end else begin
                checks = checks + 1;
                if (u_cpu.exwb_regWrite !== 1'b0)
                    fail("a bubble (flushed instruction) wrote a register");
            end
        end
    end

    // ======================================================================
    // RAM bus monitor (CS/OE/WR are active low)
    // ======================================================================
    always @(clk) begin
        #1;
        if (!rst) begin
            protoChecks = protoChecks + 1;
            // chip not selected: nobody may drive the bus
            if (CS_n === 1'b1 && data !== {`WORD_W{1'bz}}) begin
                protoErrors = protoErrors + 1;
                $display("    BUS ERROR @cycle %0d: bus driven while CS = 1", cycle);
            end
            // read: WR must be high and the RAM must drive real data
            if (OE_n === 1'b0 && (CS_n !== 1'b0 || WR_n !== 1'b1 || ^data === 1'bx)) begin
                protoErrors = protoErrors + 1;
                $display("    BUS ERROR @cycle %0d: bad read cycle", cycle);
            end
            // write: chip selected, output disabled, CPU driving real data
            if (WR_n === 1'b0 && (CS_n !== 1'b0 || OE_n !== 1'b1 || ^data === 1'bx)) begin
                protoErrors = protoErrors + 1;
                $display("    BUS ERROR @cycle %0d: bad write cycle", cycle);
            end
        end
    end

    always @(negedge WR_n) wrPulses = wrPulses + 1;

    // ======================================================================
    // Program control
    // ======================================================================
    // main.asm: default program (also the rom.v default) (45 instructions, assembled with crASM)
    task load_main;
        begin
            u_rom.DATA[0] = 49'h10010000000A;   // ld r1, #$0000000A
            u_rom.DATA[1] = 49'h100200000003;   // ld r2, #3
            u_rom.DATA[2] = 49'h382300000002;   // add r3, r1, r2
            u_rom.DATA[3] = 49'h3064000000FF;   // add r4, r3, #$FF
            u_rom.DATA[4] = 49'h488500000001;   // sub r5, r4, r1
            u_rom.DATA[5] = 49'h40A600000002;   // sub r6, r5, #2
            u_rom.DATA[6] = 49'h58C700000004;   // and r7, r6, r4
            u_rom.DATA[7] = 49'h50880000000F;   // and r8, r4, #$0F
            u_rom.DATA[8] = 49'h690900000001;   // or r9, r8, r1
            u_rom.DATA[9] = 49'h612A000000F0;   // or r10, r9, #$F0
            u_rom.DATA[10] = 49'h794B00000009;  // xor r11, r10, r9
            u_rom.DATA[11] = 49'h716C000000FF;  // xor r12, r11, #$FF
            u_rom.DATA[12] = 49'h898D00000000;  // not r13, r12
            u_rom.DATA[13] = 49'h902E00000004;  // sl r14, r1, #4
            u_rom.DATA[14] = 49'h982F00000002;  // sl r15, r1, r2
            u_rom.DATA[15] = 49'hA1D000000002;  // sr r16, r14, #2
            u_rom.DATA[16] = 49'hA9D100000002;  // sr r17, r14, r2
            u_rom.DATA[17] = 49'h260000000010;  // st r16, $10
            u_rom.DATA[18] = 49'h141200000010;  // ld r18, $10
            u_rom.DATA[19] = 49'h3A5300000012;  // add r19, r18, r18
            u_rom.DATA[20] = 49'h1A7400000000;  // ld r20, r19
            u_rom.DATA[21] = 49'h101500000005;  // ld r21, #5
            u_rom.DATA[22] = 49'h101600000000;  // ld r22, #0
            u_rom.DATA[23] = 49'h3AD600000015;  // add r22, r22, r21
            u_rom.DATA[24] = 49'h42B500000001;  // sub r21, r21, #1
            u_rom.DATA[25] = 49'h1100000000017; // bnz #loop
            u_rom.DATA[26] = 49'h26C000000011;  // st r22, $11
            u_rom.DATA[27] = 49'h42D70000000F;  // sub r23, r22, #15
            u_rom.DATA[28] = 49'h101800001234;  // ld r24, #$1234
            u_rom.DATA[29] = 49'h100000000001F; // bz #skip1
            u_rom.DATA[30] = 49'h101900000BAD;  // ld r25, #$BAD
            u_rom.DATA[31] = 49'h10190000600D;  // ld r25, #$600D
            u_rom.DATA[32] = 49'h303A00000000;  // add r26, r1, #0
            u_rom.DATA[33] = 49'h100000000002B; // bz #bad
            u_rom.DATA[34] = 49'h1200000000025; // bra #skip2
            u_rom.DATA[35] = 49'h101B00000BAD;  // ld r27, #$BAD
            u_rom.DATA[36] = 49'h101B00000BAD;  // ld r27, #$BAD
            u_rom.DATA[37] = 49'h101C00000028;  // ld r28, #done
            u_rom.DATA[38] = 49'h12B8000000000; // bra r28
            u_rom.DATA[39] = 49'h101D00000BAD;  // ld r29, #$BAD
            u_rom.DATA[40] = 49'h101D00000D0E;  // ld r29, #$D0E
            u_rom.DATA[41] = 49'h33A000000001;  // add r0, r29, #1
            u_rom.DATA[42] = 49'h120000000002A; // bra #end
            u_rom.DATA[43] = 49'h101E00000BAD;  // ld r30, #$BAD
            u_rom.DATA[44] = 49'h120000000002B; // bra #bad
        end
    endtask

    // Expected final state of main.asm (independent Python model of the ISA)
    task expect_main;
        begin
            check_reg(0, 32'h00000D0F);
            check_reg(1, 32'h0000000A);
            check_reg(2, 32'h00000003);
            check_reg(3, 32'h0000000D);
            check_reg(4, 32'h0000010C);
            check_reg(5, 32'h00000102);
            check_reg(6, 32'h00000100);
            check_reg(7, 32'h00000100);
            check_reg(8, 32'h0000000C);
            check_reg(9, 32'h0000000E);
            check_reg(10, 32'h000000FE);
            check_reg(11, 32'h000000F0);
            check_reg(12, 32'h0000000F);
            check_reg(13, 32'hFFFFFFF0);
            check_reg(14, 32'h000000A0);
            check_reg(15, 32'h00000050);
            check_reg(16, 32'h00000028);
            check_reg(17, 32'h00000014);
            check_reg(18, 32'h00000028);
            check_reg(19, 32'h00000050);
            check_reg(20, 32'h00000050);
            check_reg(21, 32'h00000000);
            check_reg(22, 32'h0000000F);
            check_reg(23, 32'h00000000);
            check_reg(24, 32'h00001234);
            check_reg(25, 32'h0000600D);
            check_reg(26, 32'h0000000A);
            check_reg(27, 32'h00000000);
            check_reg(28, 32'h00000028);
            check_reg(29, 32'h00000D0E);
            check_reg(30, 32'h00000000);
            check_reg(31, 32'h00000000);
            check_ram(16, 32'h00000028);   // changed by a store
            check_ram(17, 32'h0000000F);   // changed by a store
        end
    endtask

    // hazard.asm: data hazards (29 instructions, assembled with crASM)
    task load_hazard;
        begin
            u_rom.DATA[0] = 49'h100100000005;   // ld r1, #5
            u_rom.DATA[1] = 49'h302200000001;   // add r2, r1, #1
            u_rom.DATA[2] = 49'h382300000002;   // add r3, r1, r2
            u_rom.DATA[3] = 49'h382400000003;   // add r4, r1, r3
            u_rom.DATA[4] = 49'h248000000020;   // st r4, $20
            u_rom.DATA[5] = 49'h140500000020;   // ld r5, $20
            u_rom.DATA[6] = 49'h38A600000005;   // add r6, r5, r5
            u_rom.DATA[7] = 49'h48C700000005;   // sub r7, r6, r5
            u_rom.DATA[8] = 49'h140800000020;   // ld r8, $20
            u_rom.DATA[9] = 49'h250000000021;   // st r8, $21
            u_rom.DATA[10] = 49'h140900000021;  // ld r9, $21
            u_rom.DATA[11] = 49'h392900000009;  // add r9, r9, r9
            u_rom.DATA[12] = 49'h392900000009;  // add r9, r9, r9
            u_rom.DATA[13] = 49'h392900000009;  // add r9, r9, r9
            u_rom.DATA[14] = 49'h192A00000000;  // ld r10, r9
            u_rom.DATA[15] = 49'h994B00000001;  // sl r11, r10, r1
            u_rom.DATA[16] = 49'h302C00000001;  // add r12, r1, #1
            u_rom.DATA[17] = 49'h302C00000002;  // add r12, r1, #2
            u_rom.DATA[18] = 49'h318D00000000;  // add r13, r12, #0
            u_rom.DATA[19] = 49'h89AE00000000;  // not r14, r13
            u_rom.DATA[20] = 49'h79CF0000000E;  // xor r15, r14, r14
            u_rom.DATA[21] = 49'h1000000000017; // bz #ok
            u_rom.DATA[22] = 49'h101000000BAD;  // ld r16, #$BAD
            u_rom.DATA[23] = 49'h101000000001;  // ld r16, #1
            u_rom.DATA[24] = 49'h24C000000050;  // st r6, $50
            u_rom.DATA[25] = 49'h141100000010;  // ld r17, $10
            u_rom.DATA[26] = 49'h141200000050;  // ld r18, $50
            u_rom.DATA[27] = 49'h1413000000C5;  // ld r19, $C5
            u_rom.DATA[28] = 49'h120000000001C; // bra #end
        end
    endtask

    // Expected final state of hazard.asm (independent Python model of the ISA)
    task expect_hazard;
        begin
            check_reg(0, 32'h00000000);
            check_reg(1, 32'h00000005);
            check_reg(2, 32'h00000006);
            check_reg(3, 32'h0000000B);
            check_reg(4, 32'h00000010);
            check_reg(5, 32'h00000010);
            check_reg(6, 32'h00000020);
            check_reg(7, 32'h00000010);
            check_reg(8, 32'h00000010);
            check_reg(9, 32'h00000080);
            check_reg(10, 32'h00000080);
            check_reg(11, 32'h00001000);
            check_reg(12, 32'h00000007);
            check_reg(13, 32'h00000007);
            check_reg(14, 32'hFFFFFFF8);
            check_reg(15, 32'h00000000);
            check_reg(16, 32'h00000001);
            check_reg(17, 32'h81AF1549);
            check_reg(18, 32'h00000020);
            check_reg(19, 32'h432B4896);
            check_reg(20, 32'h00000000);
            check_reg(21, 32'h00000000);
            check_reg(22, 32'h00000000);
            check_reg(23, 32'h00000000);
            check_reg(24, 32'h00000000);
            check_reg(25, 32'h00000000);
            check_reg(26, 32'h00000000);
            check_reg(27, 32'h00000000);
            check_reg(28, 32'h00000000);
            check_reg(29, 32'h00000000);
            check_reg(30, 32'h00000000);
            check_reg(31, 32'h00000000);
            check_ram(32, 32'h00000010);   // changed by a store
            check_ram(33, 32'h00000010);   // changed by a store
            check_ram(80, 32'h00000020);   // changed by a store
        end
    endtask

    // branch.asm: control hazards (30 instructions, assembled with crASM)
    task load_branch;
        begin
            u_rom.DATA[0] = 49'h100000000007;   // ld r0, #7
            u_rom.DATA[1] = 49'h244000000010;   // st r2, $10
            u_rom.DATA[2] = 49'h300E00000000;   // add r14, r0, #0
            u_rom.DATA[3] = 49'h100100000001;   // ld r1, #1
            u_rom.DATA[4] = 49'h402200000001;   // sub r2, r1, #1
            u_rom.DATA[5] = 49'h1000000000008;  // bz #t1
            u_rom.DATA[6] = 49'h302300000005;   // add r3, r1, #5
            u_rom.DATA[7] = 49'h242000000030;   // st r1, $30
            u_rom.DATA[8] = 49'h100000000000A;  // bz #t2
            u_rom.DATA[9] = 49'h100400000BAD;   // ld r4, #$BAD
            u_rom.DATA[10] = 49'h100500000022;  // ld r5, #$22
            u_rom.DATA[11] = 49'h110000000001C; // bnz #bad
            u_rom.DATA[12] = 49'h100000000000E; // bz #t2b
            u_rom.DATA[13] = 49'h100F00000BAD;  // ld r15, #$BAD
            u_rom.DATA[14] = 49'h30A600000000;  // add r6, r5, #0
            u_rom.DATA[15] = 49'h1100000000011; // bnz #t3
            u_rom.DATA[16] = 49'h100700000BAD;  // ld r7, #$BAD
            u_rom.DATA[17] = 49'h100800000015;  // ld r8, #t4
            u_rom.DATA[18] = 49'h1290000000000; // bra r8
            u_rom.DATA[19] = 49'h100900000BAD;  // ld r9, #$BAD
            u_rom.DATA[20] = 49'h100900000BAD;  // ld r9, #$BAD
            u_rom.DATA[21] = 49'h100A0000600D;  // ld r10, #$600D
            u_rom.DATA[22] = 49'h140B00000030;  // ld r11, $30
            u_rom.DATA[23] = 49'h1200000000019; // bra #t5
            u_rom.DATA[24] = 49'h120000000001C; // bra #bad
            u_rom.DATA[25] = 49'h120000000001A; // bra #t6
            u_rom.DATA[26] = 49'h100C0000C0DE;  // ld r12, #$C0DE
            u_rom.DATA[27] = 49'h120000000001B; // bra #end
            u_rom.DATA[28] = 49'h100D00000BAD;  // ld r13, #$BAD
            u_rom.DATA[29] = 49'h120000000001C; // bra #bad
        end
    endtask

    // Expected final state of branch.asm (independent Python model of the ISA)
    task expect_branch;
        begin
            check_reg(0, 32'h00000007);
            check_reg(1, 32'h00000001);
            check_reg(2, 32'h00000000);
            check_reg(3, 32'h00000000);
            check_reg(4, 32'h00000000);
            check_reg(5, 32'h00000022);
            check_reg(6, 32'h00000022);
            check_reg(7, 32'h00000000);
            check_reg(8, 32'h00000015);
            check_reg(9, 32'h00000000);
            check_reg(10, 32'h0000600D);
            check_reg(11, 32'h489E4C69);
            check_reg(12, 32'h0000C0DE);
            check_reg(13, 32'h00000000);
            check_reg(14, 32'h00000007);
            check_reg(15, 32'h00000000);
            check_reg(16, 32'h00000000);
            check_reg(17, 32'h00000000);
            check_reg(18, 32'h00000000);
            check_reg(19, 32'h00000000);
            check_reg(20, 32'h00000000);
            check_reg(21, 32'h00000000);
            check_reg(22, 32'h00000000);
            check_reg(23, 32'h00000000);
            check_reg(24, 32'h00000000);
            check_reg(25, 32'h00000000);
            check_reg(26, 32'h00000000);
            check_reg(27, 32'h00000000);
            check_reg(28, 32'h00000000);
            check_reg(29, 32'h00000000);
            check_reg(30, 32'h00000000);
            check_reg(31, 32'h00000000);
            check_ram(16, 32'h00000000);   // changed by a store
        end
    endtask

    // instList.asm: professor example listing instListV3.asm (21 instructions, assembled with crASM)
    task load_instlist;
        begin
            u_rom.DATA[0] = 49'h1001ABCDEF12;   // ld r1, #$ABCDEF12
            u_rom.DATA[1] = 49'h140100000200;   // ld r1, $200
            u_rom.DATA[2] = 49'h242000000200;   // st r1, $200
            u_rom.DATA[3] = 49'h391F0000000A;   // add r31, r8, r10
            u_rom.DATA[4] = 49'h304100000001;   // add r1, r2, #1
            u_rom.DATA[5] = 49'h488300000005;   // sub r3, r4, r5
            u_rom.DATA[6] = 49'h40E600000001;   // sub r6, r7, #1
            u_rom.DATA[7] = 49'h894900000000;   // not r9, r10
            u_rom.DATA[8] = 49'h718BDEADBEEF;   // xor r11, r12, #$DEADBEEF
            u_rom.DATA[9] = 49'h79CD0000000F;   // xor r13, r14, r15
            u_rom.DATA[10] = 49'h523000000001;  // and r16, r17, #1
            u_rom.DATA[11] = 49'h5A7200000014;  // and r18, r19, r20
            u_rom.DATA[12] = 49'h62D5AAAAAAAA;  // or r21, r22, #$AAAAAAAA
            u_rom.DATA[13] = 49'h6B1700000019;  // or r23, r24, r25
            u_rom.DATA[14] = 49'hA37A00000001;  // sr r26, r27, #1
            u_rom.DATA[15] = 49'hAB7A00000005;  // sr r26, r27, r5
            u_rom.DATA[16] = 49'h93BC00000001;  // sl r28, r29, #1
            u_rom.DATA[17] = 49'h9BBC0000001E;  // sl r28, r29, r30
            u_rom.DATA[18] = 49'h1100000000012; // bnz #loop
            u_rom.DATA[19] = 49'h1000000000012; // bz #loop
            u_rom.DATA[20] = 49'h1200000000012; // bra #loop
        end
    endtask

    // Expected final state of instList.asm (independent Python model of the ISA)
    task expect_instlist;
        begin
            check_reg(0, 32'h00000000);
            check_reg(1, 32'h00000001);
            check_reg(2, 32'h00000000);
            check_reg(3, 32'h00000000);
            check_reg(4, 32'h00000000);
            check_reg(5, 32'h00000000);
            check_reg(6, 32'hFFFFFFFF);
            check_reg(7, 32'h00000000);
            check_reg(8, 32'h00000000);
            check_reg(9, 32'hFFFFFFFF);
            check_reg(10, 32'h00000000);
            check_reg(11, 32'hDEADBEEF);
            check_reg(12, 32'h00000000);
            check_reg(13, 32'h00000000);
            check_reg(14, 32'h00000000);
            check_reg(15, 32'h00000000);
            check_reg(16, 32'h00000000);
            check_reg(17, 32'h00000000);
            check_reg(18, 32'h00000000);
            check_reg(19, 32'h00000000);
            check_reg(20, 32'h00000000);
            check_reg(21, 32'hAAAAAAAA);
            check_reg(22, 32'h00000000);
            check_reg(23, 32'h00000000);
            check_reg(24, 32'h00000000);
            check_reg(25, 32'h00000000);
            check_reg(26, 32'h00000000);
            check_reg(27, 32'h00000000);
            check_reg(28, 32'h00000000);
            check_reg(29, 32'h00000000);
            check_reg(30, 32'h00000000);
            check_reg(31, 32'h00000000);
        end
    endtask

    task check_reg(input integer r, input [`WORD_W-1:0] want);
        begin
            checks = checks + 1;
            if (dutReg(r) !== want) begin
                fail("final register value");
                if (testErrors <= 12)
                    $display("        r%0d = %h, expected %h", r, dutReg(r), want);
            end
        end
    endtask

    task check_ram(input integer a, input [`WORD_W-1:0] want);
        begin
            checks = checks + 1;
            if (u_ram.mem[a] !== want) begin
                fail("final RAM value");
                if (testErrors <= 12)
                    $display("        RAM[%0d] = %h, expected %h", a, u_ram.mem[a], want);
            end
        end
    endtask

    // Put every RAM word back to its starting value (same formula as ram.v).
    task restore_ram;
        begin
            for (i = 0; i < `RAM_DEPTH; i = i + 1)
                u_ram.mem[i] = (i + 1) * 32'h9E3779B9;
        end
    endtask

    // Reset the CPU and start a program.
    //   which = 0: keep the program in rom.v (loaded by the ROM on reset)
    //   which = 1..4: replace it with one of the test programs above
    task start_program(input integer which);
        begin
            checking = 1'b0;
            @(negedge clk);
            rst = 1'b1;                    // rising edge: ROM loads rom.v program
            #1;
            case (which)
                1: load_main;
                2: load_hazard;
                3: load_branch;
                4: load_instlist;
                default: ;
            endcase
            // The RAM has no reset. Before a built-in test program, put its
            // starting contents back (like a power cycle), so the result
            // does not depend on what an earlier program (for example one
            // pasted into rom.v for T1) stored.
            if (which != 0) restore_ram;
            @(posedge clk);                // CPU, register file, flags reset
            @(negedge clk);
            for (i = 0; i < 32; i = i + 1)          refR[i]   = 32'd0;
            for (i = 0; i < `RAM_DEPTH; i = i + 1)  refRam[i] = u_ram.mem[i];
            refZ = 1'b0; refPC = 0;
            retired = 0; stores = 0; wrPulses = 0; selfLoops = 0;
            rst = 1'b0;
            checking = 1'b1;
        end
    endtask

    // Run, then compare the whole register file and RAM with the model.
    // Timing: just after a rising edge the register file holds the result
    // of every instruction the model has executed (the checker steps the
    // model while an instruction is in WB, and the write happens at the
    // following rising edge). So the registers are compared first; then
    // the instruction now in WB is stepped and checked (a store in WB has
    // already pulsed WR during its EX cycle) and the RAM is compared.
    task run_and_compare(input integer cycles);
        begin
            repeat (cycles) @(posedge clk);
            #1;
            checking = 1'b0;
            for (i = 0; i < 32; i = i + 1) begin
                checks = checks + 1;
                if (dutReg(i) !== refR[i]) begin
                    fail("register differs from the reference model");
                    if (testErrors <= 12)
                        $display("        r%0d = %h, model %h", i, dutReg(i), refR[i]);
                end
            end
            if (u_cpu.exwb_valid === 1'b1) ref_step_and_compare;
            for (i = 0; i < `RAM_DEPTH; i = i + 1) begin
                checks = checks + 1;
                if (u_ram.mem[i] !== refRam[i]) begin
                    fail("RAM word differs from the reference model");
                    if (testErrors <= 12)
                        $display("        RAM[%0d] = %h, model %h", i, u_ram.mem[i], refRam[i]);
                end
            end
            checks = checks + 1;
            if (wrPulses != stores) fail("number of RAM write pulses != stores executed");
            checks = checks + 1;
            if (retired == 0) fail("no instruction completed");
            $display("    %0d instructions completed in %0d cycles, %0d store(s), %0d RAM write pulse(s)",
                     retired, cycles, stores, wrPulses);
        end
    endtask

    task print_registers;
        begin
            $display("    Final register file:");
            for (i = 0; i < 32; i = i + 4)
                $display("      r%-2d = %h   r%-2d = %h   r%-2d = %h   r%-2d = %h",
                         i, dutReg(i), i+1, dutReg(i+1), i+2, dutReg(i+2), i+3, dutReg(i+3));
            $display("    RAM words different from their starting values:");
            for (i = 0; i < `RAM_DEPTH; i = i + 1)
                if (u_ram.mem[i] !== (i + 1) * 32'h9E3779B9)
                    $display("      RAM[%0d] = %h", i, u_ram.mem[i]);
            if (stores != 0)
                $display("      (%0d store(s) executed; a store of the value already there changes nothing)", stores);
        end
    endtask

    // ======================================================================
    // Test sequence
    // ======================================================================
    initial begin
        $dumpfile("cpu.vcd");
        $dumpvars(0, cpu_tb);   // includes every register: the register file
                                // keeps each one in its own generate block
                                // (u_cpu.u_regfile.g_reg[n].value)

        $display("==============================================================");
        $display(" ECE4375 Final Project - 4-stage pipelined CPU testbench");
        $display(" IF -> ID -> EX -> WB, forwarding + branch flush");
        $display("==============================================================");

        // T1 ----------------------------------------------------------
        begin_test("T1  program currently in rom.v (trace: cycle, PC, instruction, result)");
        verbose = 1'b1;
        start_program(0);
        run_and_compare(150);
        print_registers;
        verbose = 1'b0;
        end_test;

        // T2 ----------------------------------------------------------
        begin_test("T2  main.asm: every instruction and addressing mode, loop, branches");
        start_program(1);
        run_and_compare(150);
        expect_main;
        end_test;

        // T3 ----------------------------------------------------------
        begin_test("T3  hazard.asm: data hazards at distance 1, 2, 3, load-use, store data");
        start_program(2);
        run_and_compare(100);
        expect_hazard;
        end_test;

        // T4 ----------------------------------------------------------
        begin_test("T4  branch.asm: flushes change nothing, branches keep flags, no forward from a store");
        start_program(3);
        run_and_compare(100);
        expect_branch;
        end_test;

        // T5 ----------------------------------------------------------
        begin_test("T5  instListV3.asm: the professor's example instruction listing");
        start_program(4);
        run_and_compare(100);
        expect_instlist;
        end_test;

        // T6 ----------------------------------------------------------
        begin_test("T6  reset in the middle of main.asm clears the CPU, then it reruns");
        start_program(1);
        repeat (25) @(posedge clk);            // stop partway through
        @(negedge clk);
        checking = 1'b0;
        rst = 1'b1;
        #1 load_main;                          // ROM reloaded on reset; use main.asm
        restore_ram;
        @(posedge clk); #1;
        checks = checks + 1;
        if (u_cpu.pc !== 0 || u_cpu.ifid_valid !== 0 || u_cpu.idex_valid !== 0 ||
            u_cpu.exwb_valid !== 0)
            fail("pipeline not cleared by reset");
        for (i = 0; i < 32; i = i + 1) begin
            checks = checks + 1;
            if (dutReg(i) !== 32'd0) fail("register not cleared by reset");
        end
        checks = checks + 1;
        if ({u_cpu.flagZ, u_cpu.flagN, u_cpu.flagC, u_cpu.flagV} !== 4'b0000)
            fail("flags not cleared by reset");
        $display("    after reset: PC = %0d, r1 = %h, r22 = %h, flags ZNCV = %b%b%b%b",
                 u_cpu.pc, dutReg(1), dutReg(22), u_cpu.flagZ, u_cpu.flagN,
                 u_cpu.flagC, u_cpu.flagV);
        @(negedge clk);
        for (i = 0; i < 32; i = i + 1)          refR[i]   = 32'd0;
        for (i = 0; i < `RAM_DEPTH; i = i + 1)  refRam[i] = u_ram.mem[i];
        refZ = 1'b0; refPC = 0; retired = 0; stores = 0; wrPulses = 0; selfLoops = 0;
        rst = 1'b0;
        checking = 1'b1;
        run_and_compare(150);
        expect_main;
        end_test;

        // T7 ----------------------------------------------------------
        begin_test("T7  RAM bus protocol over all tests (CS/OE/WR active low, no contention)");
        checks = checks + 1;
        if (protoErrors != 0) fail("RAM bus protocol violations (see BUS ERROR lines)");
        $display("    %0d bus checks, %0d violations", protoChecks, protoErrors);
        end_test;

        // Summary -----------------------------------------------------
        $display("");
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
