`include "ctrl_encode_def.v"

// 控制器 - 扩展至30条指令
// 每新增一条指令，都需要在ctrl.v中：
// ① 添加译码线（识别该指令）；
// ② 确定其对每个控制信号的需求值；
// ③ 将其加入对应控制信号的组合逻辑。

module ctrl(Op, Funct7, Funct3, Zero, 
            RegWrite, MemWrite,
            EXTOp, ALUOp, NPCOp, 
            ALUSrc, WDSel
            );
            
   input  [6:0] Op;       // opcode
   input  [6:0] Funct7;   // funct7
   input  [2:0] Funct3;   // funct3
   input        Zero;
   
   output       RegWrite; // control signal for register write
   output       MemWrite; // control signal for memory write
   output [5:0] EXTOp;    // control signal to signed extension
   output [4:0] ALUOp;    // ALU opertion
   output [2:0] NPCOp;    // next pc operation
   output       ALUSrc;   // ALU source for B 
   output [1:0] WDSel;    // (register) write data selection
   
   //  指令译码
   // 每条指令通过opcode（7位）+ funct3（3位）+ funct7[5]（1位）的组合来唯一识别
   // 新增的译码线按指令类型分组：

   // U-type
   wire LUI = ~Op[6]&Op[5]&Op[4]&~Op[3]&Op[2]&Op[1]&Op[0]; // 0110111
      
   // R-type (opcode = 0110011)
   wire rtype  = ~Op[6]&Op[5]&Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_add  = rtype & ~Funct7[5] & ~Funct3[2]&~Funct3[1]&~Funct3[0]; // funct7=0x00, funct3=000
   wire i_sub  = rtype &  Funct7[5] & ~Funct3[2]&~Funct3[1]&~Funct3[0]; // funct7=0x20, funct3=000
   wire i_sll  = rtype & ~Funct7[5] & ~Funct3[2]&~Funct3[1]& Funct3[0]; // funct3=001
   wire i_slt  = rtype & ~Funct7[5] & ~Funct3[2]& Funct3[1]&~Funct3[0]; // funct3=010  ★新增
   wire i_sltu = rtype & ~Funct7[5] & ~Funct3[2]& Funct3[1]& Funct3[0]; // funct3=011  ★新增
   wire i_xor  = rtype & ~Funct7[5] &  Funct3[2]&~Funct3[1]&~Funct3[0]; // funct3=100
   wire i_srl  = rtype & ~Funct7[5] &  Funct3[2]&~Funct3[1]& Funct3[0]; // funct3=101
   wire i_sra  = rtype &  Funct7[5] &  Funct3[2]&~Funct3[1]& Funct3[0]; // funct3=101, funct7=0x20
   wire i_or   = rtype & ~Funct7[5] &  Funct3[2]& Funct3[1]&~Funct3[0]; // funct3=110
   wire i_and  = rtype & ~Funct7[5] &  Funct3[2]& Funct3[1]& Funct3[0]; // funct3=111

   // I-type load (opcode = 0000011)
   wire itype_l = ~Op[6]&~Op[5]&~Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_lw    = itype_l & ~Funct3[2]& Funct3[1]&~Funct3[0]; // funct3=010

   // I-type 算术 (opcode = 0010011)
   wire itype_r  = ~Op[6]&~Op[5]&Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_addi   = itype_r & ~Funct3[2]&~Funct3[1]&~Funct3[0];                  // funct3=000
   wire i_slti   = itype_r & ~Funct3[2]& Funct3[1]&~Funct3[0];                  // funct3=010  ★新增
   wire i_sltui  = itype_r & ~Funct3[2]& Funct3[1]& Funct3[0];                  // funct3=011  ★新增
   wire i_xori   = itype_r &  Funct3[2]&~Funct3[1]&~Funct3[0];                  // funct3=100  ★新增
   wire i_ori    = itype_r &  Funct3[2]& Funct3[1]&~Funct3[0];                  // funct3=110  ★新增
   wire i_andi   = itype_r &  Funct3[2]& Funct3[1]& Funct3[0];                  // funct3=111  ★新增
   wire i_slli   = itype_r & ~Funct3[2]&~Funct3[1]& Funct3[0] & ~Funct7[5];     // funct3=001  ★新增
   wire i_srli   = itype_r &  Funct3[2]&~Funct3[1]& Funct3[0] & ~Funct7[5];     // funct3=101, funct7[5]=0  ★新增
   wire i_srai   = itype_r &  Funct3[2]&~Funct3[1]& Funct3[0] &  Funct7[5];     // funct3=101, funct7[5]=1  ★新增

   // S-type (opcode = 0100011)
   wire stype = ~Op[6]&Op[5]&~Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_sw  = stype & ~Funct3[2]& Funct3[1]&~Funct3[0]; // funct3=010

   // B-type (opcode = 1100011)
   wire sbtype = Op[6]&Op[5]&~Op[4]&~Op[3]&~Op[2]&Op[1]&Op[0];
   wire i_beq  = sbtype & ~Funct3[2]&~Funct3[1]&~Funct3[0]; // funct3=000
   wire i_bne  = sbtype & ~Funct3[2]&~Funct3[1]& Funct3[0]; // funct3=001  ★新增
   wire i_blt  = sbtype &  Funct3[2]&~Funct3[1]&~Funct3[0]; // funct3=100  ★新增
   wire i_bge  = sbtype &  Funct3[2]&~Funct3[1]& Funct3[0]; // funct3=101  ★新增
   wire i_bltu = sbtype &  Funct3[2]& Funct3[1]&~Funct3[0]; // funct3=110  ★新增
   wire i_bgeu = sbtype &  Funct3[2]& Funct3[1]& Funct3[0]; // funct3=111  ★新增

   // J-type
   wire i_jal  = Op[6]&Op[5]&~Op[4]&Op[3]&Op[2]&Op[1]&Op[0]; // 1101111

   // I-type jalr (opcode = 1100111) ★新增
   wire i_jalr = Op[6]&Op[5]&~Op[4]&~Op[3]&Op[2]&Op[1]&Op[0]; // 1100111

   //  控制信号生成

   // RegWrite: 需要写寄存器的指令 ★新增itype_r和i_jalr
   assign RegWrite = rtype | itype_r | LUI | itype_l | i_jal | i_jalr;

   // MemWrite: 需要写内存的指令
   assign MemWrite = stype;

   // ALUSrc: ALU的B端来自立即数(=1)还是寄存器(=0) ★新增i_jalr
   assign ALUSrc = itype_r | LUI | itype_l | stype | i_jalr;

   //  ★ 立即数扩展 EXTOp
   // EXT_CTRL_ITYPE_SHAMT  6'b100000
   // EXT_CTRL_ITYPE        6'b010000
   // EXT_CTRL_STYPE        6'b001000
   // EXT_CTRL_BTYPE        6'b000100
   // EXT_CTRL_UTYPE        6'b000010
   // EXT_CTRL_JTYPE        6'b000001
   // 我们把EXT信号分配给下面这些类型的指令
   // EXTOp[i]表示五位信号中第 i 位的信号为 1
   assign EXTOp[5] = i_slli | i_srli | i_srai;  // SHAMT ★新增                                  // SHAMT
   assign EXTOp[4] = i_addi | i_slti | i_sltui | i_xori | i_ori | i_andi | itype_l | i_jalr; // I-type ★新增 jalr
   assign EXTOp[3] = stype;                                                               // S-type
   assign EXTOp[2] = sbtype;                                                              // B-type
   assign EXTOp[1] = LUI;                                                                 // U-type
   assign EXTOp[0] = i_jal;                                                               // J-type

   //  WDSel: 写回数据选择
   // WDSel_FromALU  2'b00
   // WDSel_FromMEM  2'b01
   // WDSel_FromPC   2'b10
   assign WDSel[1] = i_jal | i_jalr;   // jal/★新增 jalr写回PC+4
   assign WDSel[0] = itype_l;          // lw写回内存数据

   //  NPCOp: 下一条PC
   // NPC_PLUS4   3'b000
   // NPC_BRANCH  3'b001
   // NPC_JUMP    3'b010
   // NPC_JALR    3'b100
   assign NPCOp[2] = i_jalr; // NPCOp[2]=i_jalr ★新增
   assign NPCOp[1] = i_jal; 

   // 所有B型分支统一用NPCOp[0]，条件成立（Zero=1）时跳转
   assign NPCOp[0] = sbtype & Zero;  // B型指令且条件成立时跳转 ★新增 从i_beq&Zero改为sbtype&Zero

   //  ALUOp: ALU操作码
   // 指令 → ALUOp 映射:
   //   lui              → ALUOp_lui   00001
   //   add/addi/lw/sw   → ALUOp_add   00011
   //   sub/beq          → ALUOp_sub   00100
   //   bne              → ALUOp_bne   00101
   //   blt              → ALUOp_blt   00110
   //   bge              → ALUOp_bge   00111
   //   bltu             → ALUOp_bltu  01000
   //   bgeu             → ALUOp_bgeu  01001
   //   slt/slti         → ALUOp_slt   01010
   //   sltu/sltui       → ALUOp_sltu  01011
   //   xor/xori         → ALUOp_xor   01100
   //   or/ori           → ALUOp_or    01101
   //   and/andi         → ALUOp_and   01110
   //   sll/slli         → ALUOp_sll   01111
   //   srl/srli         → ALUOp_srl   10000
   //   sra/srai         → ALUOp_sra   10001
   //   jalr             → ALUOp_add   00011 

   // ★新增 完全重写ALUOp的信号映射
   // ALUOp[i]表示五位信号中第 i 位的信号为 1
   // 先列出所有18种运算的5位编码，再逐位分析哪些指令需要该位为1，最后用assign语句将这些指令信号或在一起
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