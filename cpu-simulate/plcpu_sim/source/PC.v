module PC( clk, rst, en, NPC, PC );
  input              clk;
  input              rst;
  input              en;   // ⭐️新增：使能信号en=1,不阻塞;en=0，阻塞，PC保持不变
  input       [31:0] NPC;
  output reg  [31:0] PC;
 
   always @(posedge clk, posedge rst) begin
     if (rst) 
        PC <= 32'h0000_0000;
     else if (en) // ⭐️新增，流水线中检测到load-use冒险时需要stall一个周期，此时PC不能更新（否则会跳过一条指令）
        PC <= NPC;
     // else: 保持当前PC（load-use stall）
        $write("\n pc = %h: ", PC);
   end 
 endmodule
