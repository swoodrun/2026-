// pl_reg 通用流水线寄存器
// 参数化的流水线寄存器模块，通过WIDTH参数控制位宽，用于实现IF/ID（64位）、ID/EX（194位）、EX/MEM（146位）、MEM/WB（136位）四组流水线寄存器
module pl_reg #(parameter WIDTH = 32)(
    input              clk,
    input              rst,
    input              flush,  // 清零（插入气泡）：分支/跳转时使用 ⭐️新增
    input              en,     // 使能（0=保持/stall，1=正常更新） ⭐️新增
    input  [WIDTH-1:0] in,
    output reg [WIDTH-1:0] out
);
    always @(posedge clk, posedge rst) begin
        if (rst)
            out <= 0;
        else if (flush)   // flush优先级高于en
            out <= 0;
        else if (en)
            out <= in;
        // else: 保持当前值（load-use stall）
    end
endmodule

// 为实现load-use冒险检测（需要stall时保持IF/ID不变并对ID/EX插入气泡）和分支清除（需要对IF/ID和ID/EX清零），
// 必须新增flush和en两个控制端口
// flush优先级高于en是因为：当stall和flush同时发生时（理论上不会同时，但为安全起见），应清除而非保持
