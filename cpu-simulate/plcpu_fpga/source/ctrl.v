`include "ctrl_encode_def.v"

// 流水线控制器 - 支持30条指令
// 与单周期ctrl.v的区别：
//   1. 多了MemRead输出（load-use冒险检测需要）
//   2. NPCOp为5位（ctrl_encode_def.v定义）
//   3. ctrl不直接参与分支判断，Zero信号在EX阶段由PLCPU处理

module ctrl(Op, Funct7, Funct3, Zero,
            RegWrite, MemWrite, MemRead,
            EXTOp, ALUOp, NPCOp,
            ALUSrc, WDSel
            );

   input  [6:0] Op;
   input  [6:0] Funct7;
   input  [2:0] Funct3;
   input        Zero;

   output       RegWrite;
   output       MemWrite;
   output       MemRead;
   output [5:0] EXTOp;
   output [4:0] ALUOp;
   output [4:0] NPCOp;    // 5-bit（与ctrl_encode_def.v一致）
   output       ALUSrc;
   output [1:0] WDSel;

   // =====================================================
   //  指令译码（与单周期完全相同）
   // =====================================================

   // U-type
   wire LUI = ~Op[6]&Op[5]&Op[4]&~Op[3]&Op[2]&Op[1]&Op[0]; // 0110111

   // R-type (opcode = 0110011)
   wire rtype  = ~Op[6]&Op[5]&Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_add  = rtype & ~Funct7[5] & ~Funct3[2]&~Funct3[1]&~Funct3[0];
   wire i_sub  = rtype &  Funct7[5] & ~Funct3[2]&~Funct3[1]&~Funct3[0];
   wire i_sll  = rtype & ~Funct7[5] & ~Funct3[2]&~Funct3[1]& Funct3[0];
   wire i_slt  = rtype & ~Funct7[5] & ~Funct3[2]& Funct3[1]&~Funct3[0];
   wire i_sltu = rtype & ~Funct7[5] & ~Funct3[2]& Funct3[1]& Funct3[0];
   wire i_xor  = rtype & ~Funct7[5] &  Funct3[2]&~Funct3[1]&~Funct3[0];
   wire i_srl  = rtype & ~Funct7[5] &  Funct3[2]&~Funct3[1]& Funct3[0];
   wire i_sra  = rtype &  Funct7[5] &  Funct3[2]&~Funct3[1]& Funct3[0];
   wire i_or   = rtype & ~Funct7[5] &  Funct3[2]& Funct3[1]&~Funct3[0];
   wire i_and  = rtype & ~Funct7[5] &  Funct3[2]& Funct3[1]& Funct3[0];

   // I-type load (opcode = 0000011)
   wire itype_l = ~Op[6]&~Op[5]&~Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_lw    = itype_l & ~Funct3[2]& Funct3[1]&~Funct3[0];

   // I-type 算术 (opcode = 0010011)
   wire itype_r  = ~Op[6]&~Op[5]&Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_addi   = itype_r & ~Funct3[2]&~Funct3[1]&~Funct3[0];
   wire i_slti   = itype_r & ~Funct3[2]& Funct3[1]&~Funct3[0];
   wire i_sltui  = itype_r & ~Funct3[2]& Funct3[1]& Funct3[0];
   wire i_xori   = itype_r &  Funct3[2]&~Funct3[1]&~Funct3[0];
   wire i_ori    = itype_r &  Funct3[2]& Funct3[1]&~Funct3[0];
   wire i_andi   = itype_r &  Funct3[2]& Funct3[1]& Funct3[0];
   wire i_slli   = itype_r & ~Funct3[2]&~Funct3[1]& Funct3[0] & ~Funct7[5];
   wire i_srli   = itype_r &  Funct3[2]&~Funct3[1]& Funct3[0] & ~Funct7[5];
   wire i_srai   = itype_r &  Funct3[2]&~Funct3[1]& Funct3[0] &  Funct7[5];

   // S-type (opcode = 0100011)
   wire stype = ~Op[6]&Op[5]&~Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_sw  = stype & ~Funct3[2]& Funct3[1]&~Funct3[0];

   // B-type (opcode = 1100011)
   wire sbtype = Op[6]&Op[5]&~Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_beq  = sbtype & ~Funct3[2]&~Funct3[1]&~Funct3[0];
   wire i_bne  = sbtype & ~Funct3[2]&~Funct3[1]& Funct3[0];
   wire i_blt  = sbtype &  Funct3[2]&~Funct3[1]&~Funct3[0];
   wire i_bge  = sbtype &  Funct3[2]&~Funct3[1]& Funct3[0];
   wire i_bltu = sbtype &  Funct3[2]& Funct3[1]&~Funct3[0];
   wire i_bgeu = sbtype &  Funct3[2]& Funct3[1]& Funct3[0];

   // J-type
   wire i_jal  = Op[6]&Op[5]&~Op[4]&Op[3]&Op[2]&Op[1]&Op[0]; // 1101111

   // I-type jalr (opcode = 1100111)
   wire i_jalr = Op[6]&Op[5]&~Op[4]&~Op[3]&Op[2]&Op[1]&Op[0]; // 1100111

   // =====================================================
   //  控制信号
   // =====================================================

   assign RegWrite = rtype | itype_r | LUI | itype_l | i_jal | i_jalr;
   assign MemWrite = stype;
   assign MemRead  = itype_l;   // 仅lw需要读内存（用于load-use冒险检测）
   assign ALUSrc   = itype_r | LUI | itype_l | stype | i_jalr;

   // EXTOp
   assign EXTOp[5] = i_slli | i_srli | i_srai;
   assign EXTOp[4] = i_addi | i_slti | i_sltui | i_xori | i_ori | i_andi | itype_l | i_jalr;
   assign EXTOp[3] = stype;
   assign EXTOp[2] = sbtype;
   assign EXTOp[1] = LUI;
   assign EXTOp[0] = i_jal;

   // WDSel
   assign WDSel[1] = i_jal | i_jalr;
   assign WDSel[0] = itype_l;

   // NPCOp（5位）
   // bit[0]=分支指令标志（在EX阶段由PLCPU与Zero做AND后决定是否跳转）
   // bit[1]=jal（无条件跳转）
   // bit[2]=jalr（无条件跳转，目标=rs1+imm）
   assign NPCOp[4] = 0;
   assign NPCOp[3] = 0;
   assign NPCOp[2] = i_jalr;
   assign NPCOp[1] = i_jal;
   assign NPCOp[0] = sbtype;  // 所有B型指令置1，EX阶段再与Zero做AND

   // ALUOp（与单周期完全相同）
   assign ALUOp[4] = i_srl | i_srli | i_sra | i_srai;

   assign ALUOp[3] = i_xor | i_xori | i_or | i_ori | i_and | i_andi
                   | i_sll | i_slli
                   | i_bltu | i_bgeu
                   | i_slt | i_slti | i_sltu | i_sltui;

   assign ALUOp[2] = i_sub | i_beq
                   | i_bne | i_blt | i_bge
                   | i_xor | i_xori | i_or | i_ori | i_and | i_andi
                   | i_sll | i_slli;

   assign ALUOp[1] = i_add | i_addi | itype_l | stype | i_jalr
                   | i_blt | i_bge
                   | i_slt | i_slti | i_sltu | i_sltui
                   | i_and | i_andi
                   | i_sll | i_slli;

   assign ALUOp[0] = LUI
                   | i_add | i_addi | itype_l | stype | i_jalr
                   | i_bne | i_bge
                   | i_bgeu
                   | i_sltu | i_sltui
                   | i_or | i_ori
                   | i_sll | i_slli
                   | i_sra | i_srai;

endmodule
