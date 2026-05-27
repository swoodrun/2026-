`include "ctrl_encode_def.v"
// data memory
module dm(clk, DMWr, DMRe, addr, din, dout);
   input          clk;
   input          DMWr;
   input          DMRe;   // ⭐️新增 读使能 流水线需要，仿真中读出是组合逻辑，不依赖此信号
   // 作为load-use冒险检测信号（EX_MemRead）的来源
   
   input  [31:0]  addr;
   input  [31:0]  din;
   output reg [31:0]  dout;
   
   reg [31:0] dmem[127:0];
   
   always @(posedge clk)
      if (DMWr) begin
         dmem[addr[8:2]] <= din;
         $write(" memaddr = %h, memdata = %h", addr[31:0], din);
      end
   
     //load（组合逻辑读出）
     always @(*) begin
         dout <= dmem[addr[8:2]];
     end
     
endmodule
