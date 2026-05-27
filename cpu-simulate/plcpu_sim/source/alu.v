`include "ctrl_encode_def.v"
// 流水线CPU复用了单周期的核心运算模块（alu.v、EXT.v、RF.v）
// ALU模块 - 扩展至30条指令

module alu(A, B, ALUOp, C, Zero);
   input  signed [31:0] A, B;
   input         [4:0]  ALUOp;
   output signed [31:0] C;
   output Zero;  // condition flag: 对B型指令，条件成立时为1
   
   reg [31:0] C;
   integer    i;
       
   always @( * ) begin
      case ( ALUOp )
         `ALUOp_lui:  C = B;
         `ALUOp_add:  C = A + B;
         `ALUOp_sub:  C = A - B;                                          // beq也用sub
         `ALUOp_xor:  C = A ^ B;
         `ALUOp_or:   C = A | B;
         `ALUOp_and:  C = A & B;
         `ALUOp_sll:  C = A << B[4:0];
         `ALUOp_srl:  C = A >> B[4:0];
         `ALUOp_sra:  C = A >>> B[4:0];
         // ===== 新增 =====
         `ALUOp_slt:  C = (A < B) ? 32'b1 : 32'b0;                       // 有符号比较
         `ALUOp_sltu: C = ($unsigned(A) < $unsigned(B)) ? 32'b1 : 32'b0;  // 无符号比较
         `ALUOp_bne:  C = A - B;    // bne: Zero在下面单独处理
         `ALUOp_blt:  C = A - B;    // blt
         `ALUOp_bge:  C = A - B;    // bge
         `ALUOp_bltu: C = A - B;    // bltu
         `ALUOp_bgeu: C = A - B;    // bgeu
         default:     C = A;
      endcase
   end
   
   // Zero信号：对B型指令，条件成立时Zero=1
   assign Zero = (ALUOp == `ALUOp_sub)  ? (A == B) :                          // beq
                 (ALUOp == `ALUOp_bne)  ? (A != B) :                           // bne
                 (ALUOp == `ALUOp_blt)  ? (A < B) :                            // blt (有符号)
                 (ALUOp == `ALUOp_bge)  ? (A >= B) :                           // bge (有符号)
                 (ALUOp == `ALUOp_bltu) ? ($unsigned(A) < $unsigned(B)) :       // bltu (无符号)
                 (ALUOp == `ALUOp_bgeu) ? ($unsigned(A) >= $unsigned(B)) :      // bgeu (无符号)
                 (C == 32'b0);                                                  // 其他指令

endmodule