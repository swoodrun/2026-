`timescale 1ns/1ns

// 全局编码定义

// NPC control signal
`define NPC_PLUS4   3'b000
`define NPC_BRANCH  3'b001
`define NPC_JUMP    3'b010
`define NPC_JALR    3'b100 // 新增 NPC_JALR
// 原有NPC控制信号仅有PLUS4、BRANCH、JUMP三种
// jalr的目标地址计算方式完全不同——(rs1+imm)&~1，基址是寄存器值而非PC
// 因此必须新增一种NPC操作类型来区分。3位编码空间仍够用，新增100即可

// ALU control signal
`define ALU_NOP   3'b000 
`define ALU_ADD   3'b001
`define ALU_SUB   3'b010 
`define ALU_AND   3'b011
`define ALU_OR    3'b100

//EXT CTRL itype, stype, btype, utype, jtype
`define EXT_CTRL_ITYPE_SHAMT 6'b100000 // 新增 EXT_CTRL_ITYPE_SHAMT = 6'b100000
// RISC-V中slli/srli/srai指令的imm[11:0]字段中，高7位是功能码（区分逻辑移位/算术移位），低5位才是移位量shamt。
// 如果按普通I-type做12位符号扩展，会将高7位功能码也纳入立即数，导致移位量错误。
// 因此需要单独的扩展类型，只取低5位并零扩展到32位。
`define EXT_CTRL_ITYPE	6'b010000
`define EXT_CTRL_STYPE	6'b001000
`define EXT_CTRL_BTYPE	6'b000100
`define EXT_CTRL_UTYPE	6'b000010
`define EXT_CTRL_JTYPE	6'b000001

`define GPRSel_RD 2'b00
`define GPRSel_RT 2'b01
`define GPRSel_31 2'b10

`define WDSel_FromALU 2'b00
`define WDSel_FromMEM 2'b01
`define WDSel_FromPC 2'b10

// 新增指令需要slt、sltu、sll/srl/sra、lui以及bne/blt/bge/bltu/bgeu
// 共18种运算，3位编码空间不够，必须扩展到5位
`define ALUOp_nop 5'b00000
`define ALUOp_lui 5'b00001 // 新增 lui
`define ALUOp_auipc 5'b00010 // 新增 auipc
`define ALUOp_add 5'b00011
`define ALUOp_sub 5'b00100
`define ALUOp_bne 5'b00101 // 新增 bne
`define ALUOp_blt 5'b00110 // 新增 blt
`define ALUOp_bge 5'b00111 // 新增 bge
`define ALUOp_bltu 5'b01000 // 新增 bltu
`define ALUOp_bgeu 5'b01001 // 新增 bgeu
`define ALUOp_slt 5'b01010 // 新增 slt
`define ALUOp_sltu 5'b01011 // 新增 sltu
`define ALUOp_xor 5'b01100 // 新增 xor
`define ALUOp_or 5'b01101
`define ALUOp_and 5'b01110
`define ALUOp_sll 5'b01111 // 新增 sll
`define ALUOp_srl 5'b10000 // 新增 srl
`define ALUOp_sra 5'b10001 // 新增 sra

// 每条新增指令的ALUOp编码由ctrl.v中的真值表决定，ctrl_encode_def.v只负责定义宏常量名称与数值的对应关系

`define dm_word 3'b000
`define dm_halfword 3'b001
`define dm_halfword_unsigned 3'b010
`define dm_byte 3'b011
`define dm_byte_unsigned 3'b100

