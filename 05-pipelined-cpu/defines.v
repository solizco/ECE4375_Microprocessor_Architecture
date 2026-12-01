/*

Name: Nicholas Soliz
Assignment: Final Project

*/

// ============================================================================
// File    : defines.v
// Course  : ECE4375/5375 Microprocessor Architecture
// Date    : Fall 2026
// Purpose : Constants shared by every file of the CPU (bus widths, memory
//           sizes, instruction fields, opcodes, addressing modes). Change a
//           number here and every module that includes this file follows.
//
// 49-bit instruction format (from the course assembler, crASM parser.c:
//   inst = ((opcode<<2 | mode)<<42) | ((src<<5 | dst)<<32) | literal )
//
//    48     44 43  42 41   37 36   32 31                              0
//   +---------+------+-------+-------+---------------------------------+
//   | opcode  | mode |  src  |  dst  |            literal              |
//   +---------+------+-------+-------+---------------------------------+
//      5 bits  2 bits  5 bits  5 bits             32 bits
//
//   mode 0 = immediate (#value)   operand is the literal
//   mode 1 = direct    ($addr)    literal is a RAM address (LD / ST)
//   mode 2 = register  (rN)       third operand register = literal[4:0]
//
//   Fields per instruction (as the assembler fills them):
//     add rd, rs, rt    : dst = rd, src = rs, literal = rt (mode 2)
//     add rd, rs, #imm  : dst = rd, src = rs, literal = imm (mode 0)
//     ld  rd, #imm      : dst = rd, literal = imm (mode 0)
//     ld  rd, $addr     : dst = rd, literal = addr (mode 1)
//     ld  rd, rs        : dst = rd, src = rs (mode 2)
//     st  rs, $addr     : src = rs (data stored), literal = addr (mode 1)
//     not rd, rs        : dst = rd, src = rs (mode 2)
//     bz/bnz/bra #label : literal = target address (mode 0)
//     bra rs            : src = rs, target = value in rs (mode 2)
// ============================================================================
`ifndef DEFINES_V
`define DEFINES_V

// ---- Widths and sizes -------------------------------------------------------
`define WORD_W        32      // data word / register width
`define INSTR_W       49      // instruction width
`define REG_ADDR_W    5       // 32 registers
`define ROM_ADDR_W    6       // 64 ROM locations (program counter width)
`define ROM_DEPTH     64
`define RAM_ADDR_W    7       // 128 RAM locations
`define RAM_DEPTH     128

// ---- Instruction fields -----------------------------------------------------
`define F_OPCODE      48:44
`define F_MODE        43:42
`define F_SRC         41:37
`define F_DST         36:32
`define F_LITERAL     31:0
`define F_RT          4:0     // third register operand (inside the literal)

// ---- Addressing modes -------------------------------------------------------
`define MODE_IMM      2'd0
`define MODE_DIR      2'd1
`define MODE_REG      2'd2

// ---- Opcodes ----------------------------------------------------------------
`define OP_NOP        5'h00   // not an instruction: used for bubbles / empty ROM
`define OP_LD         5'h01
`define OP_ST         5'h02
`define OP_ADD        5'h03
`define OP_SUB        5'h04
`define OP_AND        5'h05
`define OP_OR         5'h06
`define OP_XOR        5'h07
`define OP_NOT        5'h08
`define OP_SL         5'h09
`define OP_SR         5'h0A
`define OP_BZ         5'h10
`define OP_BNZ        5'h11
`define OP_BRA        5'h12

// ---- Branch conditions (decoder -> EX stage) --------------------------------
`define BR_Z          2'd0    // BZ : branch if Z = 1
`define BR_NZ         2'd1    // BNZ: branch if Z = 0
`define BR_ALWAYS     2'd2    // BRA: always branch

`endif // DEFINES_V
