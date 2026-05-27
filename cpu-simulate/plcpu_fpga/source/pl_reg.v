module pl_reg #(parameter WIDTH = 32)(
    input              clk,
    input              rst,
    input              flush,  // 清零（插入气泡）：分支/跳转时使用
    input              en,     // 使能（0=保持/stall，1=正常更新）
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
