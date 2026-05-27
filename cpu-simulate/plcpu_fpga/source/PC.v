module PC( clk, rst, en, NPC, PC );
  input              clk;
  input              rst;
  input              en;   // 使能：stall时=0，PC保持不变
  input       [31:0] NPC;
  output reg  [31:0] PC;
 
   always @(posedge clk, posedge rst) begin
     if (rst) 
        PC <= 32'h0000_0000;
     else if (en)
        PC <= NPC;
     // else: 保持当前PC（load-use stall）
        $write("\n pc = %h: ", PC);
   end 
 endmodule
