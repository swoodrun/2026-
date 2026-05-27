`include "ctrl_encode_def.v"

module NPC( PC, NPCOp, IMM, NPC, APTS );  // next pc module，新增APTS端口(rs1的值)
   input  [31:0] PC;        // pc
   input  [2:0]  NPCOp;     // next pc operation
   input  [31:0] IMM;       // immediate
   input  [31:0] APTS;      // rs1的值，jalr专用，新增
   output reg [31:0] NPC;   // next pc
   
   wire [31:0] PCPLUS4;
   assign PCPLUS4 = PC + 4; // pc + 4
   
   always @(*) begin
      case (NPCOp)
          `NPC_PLUS4:  NPC = PCPLUS4;                   // PC+4
          `NPC_BRANCH: NPC = PC + IMM;                  // B-type: PC+offset
          `NPC_JUMP:   NPC = PC + IMM;                  // jal: PC+offset
          `NPC_JALR:   NPC = (APTS + IMM) & 32'hFFFFFFFE; // jalr: (rs1+imm)&~1  ★新增
          default:     NPC = PCPLUS4;
      endcase
   end 
   
endmodule