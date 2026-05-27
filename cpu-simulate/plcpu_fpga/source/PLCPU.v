`include "ctrl_encode_def.v"

// 五级流水线CPU - 支持30条指令
// 实现功能：
//   1. 数据旁路（MEM→EX, WB→EX, WB→MEM）
//   2. load-use冒险检测与stall
//   3. 分支/跳转指令flush（B型/jal/jalr）

module PLCPU(
    input      clk,
    input      reset,
    input [31:0]  inst_in,
    input [31:0]  Data_in,
    output [31:0] PC_out,
    output [31:0] Addr_out,
    output [31:0] Data_out,
    output    mem_w,
    output    mem_r,

    input  [4:0]  reg_sel,
    output [31:0] reg_data
);

    // =====================================================
    //  ID段：控制信号（来自ctrl）
    // =====================================================
    wire        RegWrite;
    wire [5:0]  EXTOp;
    wire [4:0]  ALUOp;
    wire [4:0]  NPCOp;
    wire [1:0]  WDSel;
    wire        ALUSrc;
    wire        Zero;
    wire        ID_MemWrite;
    wire        ID_MemRead;

    // 寄存器堆读出
    wire [31:0] RD1, RD2;

    // =====================================================
    //  IF/ID段：指令拆分
    // =====================================================
    wire [31:0] instr;
    wire [4:0]  rs1, rs2, rd;
    wire [6:0]  Op, Funct7;
    wire [2:0]  Funct3;
    wire [11:0] iimm, simm, bimm;
    wire [19:0] uimm, jimm;
    wire [31:0] immout;

    assign Op     = instr[6:0];
    assign Funct7 = instr[31:25];
    assign Funct3 = instr[14:12];
    assign rs1    = instr[19:15];
    assign rs2    = instr[24:20];
    assign rd     = instr[11:7];
    assign iimm   = instr[31:20];
    assign simm   = {instr[31:25], instr[11:7]};
    assign bimm   = {instr[31], instr[7], instr[30:25], instr[11:8]};
    assign uimm   = instr[31:12];
    assign jimm   = {instr[31], instr[19:12], instr[20], instr[30:21]};

    // =====================================================
    //  EX段信号
    // =====================================================
    wire [4:0]  EX_rd, EX_rs1, EX_rs2;
    wire [31:0] EX_immout, EX_RD1, EX_RD2;
    wire        EX_RegWrite, EX_MemWrite, EX_MemRead;
    wire [4:0]  EX_ALUOp;
    wire [4:0]  EX_NPCOp;   // bit0已与Zero做AND
    wire        EX_ALUSrc;
    wire [1:0]  EX_WDSel;
    wire [2:0]  EX_DMType;
    wire [31:0] EX_pc;

    // 流水线寄存器输出信号（提前声明，避免前向引用错误）
    wire [63:0]   IF_ID_out;
    wire [193:0]  ID_EX_out;
    wire [145:0]  EX_MEM_out;
    wire [135:0]  MEM_WB_out;

    // EX_NPCOp：bit0=分支条件（NPCOp_stored[0] & Zero），其余位直通
    assign EX_NPCOp = {ID_EX_out[154:151], ID_EX_out[150] & Zero};

    // =====================================================
    //  MEM段信号
    // =====================================================
    wire [4:0]  MEM_rd, MEM_rs2;
    wire [31:0] MEM_RD2, MEM_aluout;
    wire        MEM_RegWrite, MEM_MemWrite, MEM_MemRead;
    wire [1:0]  MEM_WDSel;
    wire [2:0]  MEM_DMType;

    assign mem_w = MEM_MemWrite;
    assign mem_r = MEM_MemRead;
    assign Addr_out = MEM_aluout;

    // =====================================================
    //  WB段信号
    // =====================================================
    wire [4:0]  WB_rd;
    wire [31:0] WB_aluout, WB_MemData, WB_pc;
    wire        WB_RegWrite;
    wire [1:0]  WB_WDSel;

    // =====================================================
    //  写回数据选择
    // =====================================================
    reg [31:0] WD;
    always @(*) begin
        case(WB_WDSel)
            `WDSel_FromALU: WD = WB_aluout;
            `WDSel_FromMEM: WD = WB_MemData;
            `WDSel_FromPC:  WD = WB_pc + 4;  // jal/jalr写回PC+4
            default:        WD = WB_aluout;
        endcase
    end

    // =====================================================
    //  冒险检测：load-use stall
    // EX段是lw且目标寄存器与ID段rs1/rs2相同 → stall一个周期
    // =====================================================
    wire stall;
    assign stall = EX_MemRead &&
                   (EX_rd != 5'b0) &&
                   ((EX_rd == rs1) || (EX_rd == rs2));

    // =====================================================
    //  分支/跳转flush
    // EX_NPCOp非零 → 发生跳转，清除IF和ID两级中的错误指令
    // =====================================================
    wire branch_flush;
    assign branch_flush = |EX_NPCOp[2:0];

    // =====================================================
    //  数据旁路（Forwarding Unit）
    // =====================================================
    wire [1:0] ForwardA, ForwardB;
    wire       ForwardM;

    // MEM→EX优先级高于WB→EX（更近的结果更新鲜）
    assign ForwardA =
        (MEM_RegWrite && (MEM_rd != 0) && (MEM_rd == EX_rs1)) ? 2'b10 :
        (WB_RegWrite  && (WB_rd  != 0) && (WB_rd  == EX_rs1)) ? 2'b01 :
        2'b00;

    assign ForwardB =
        (MEM_RegWrite && (MEM_rd != 0) && (MEM_rd == EX_rs2)) ? 2'b10 :
        (WB_RegWrite  && (WB_rd  != 0) && (WB_rd  == EX_rs2)) ? 2'b01 :
        2'b00;

    // WB→MEM旁路：用于sw指令，当写入的数据来源刚被WB写回
    assign ForwardM = WB_RegWrite && (WB_rd != 0) && (WB_rd == MEM_rs2);

    // =====================================================
    //  ALU输入（含旁路逻辑）
    // =====================================================
    reg [31:0] alu_in1, alu_in2;

    always @(*) begin
        case(ForwardA)
            2'b10:   alu_in1 = MEM_aluout;  // MEM→EX
            2'b01:   alu_in1 = WD;           // WB→EX
            default: alu_in1 = EX_RD1;
        endcase
    end

    always @(*) begin
        case(ForwardB)
            2'b10:   alu_in2 = MEM_aluout;  // MEM→EX
            2'b01:   alu_in2 = WD;           // WB→EX
            default: alu_in2 = EX_RD2;
        endcase
    end

    wire [31:0] A, B;
    assign A = alu_in1;
    assign B = EX_ALUSrc ? EX_immout : alu_in2;

    // 内存写入数据（含WB→MEM旁路）
    reg [31:0] memdata_wr;
    always @(*) begin
        if (ForwardM) memdata_wr = WD;
        else          memdata_wr = MEM_RD2;
    end
    assign Data_out = memdata_wr;

    // =====================================================
    //  NPC计算（内联）
    // 分支/跳转目标基于EX_pc（EX段指令原始PC），而非PC_out
    // =====================================================
    reg [31:0] NPC;
    always @(*) begin
        case(EX_NPCOp[2:0])
            3'b001: NPC = EX_pc + EX_immout;                       // B型分支成立
            3'b010: NPC = EX_pc + EX_immout;                       // jal
            3'b100: NPC = (alu_in1 + EX_immout) & 32'hFFFFFFFE;   // jalr: (rs1+imm)&~1
            default: NPC = PC_out + 4;                              // 顺序
        endcase
    end

    // =====================================================
    //  模块实例化
    // =====================================================

    ctrl U_ctrl(
        .Op(Op), .Funct7(Funct7), .Funct3(Funct3), .Zero(Zero),
        .RegWrite(RegWrite), .MemWrite(ID_MemWrite), .MemRead(ID_MemRead),
        .EXTOp(EXTOp), .ALUOp(ALUOp), .NPCOp(NPCOp),
        .ALUSrc(ALUSrc), .WDSel(WDSel)
    );

    // PC：stall时保持（en=~stall）
    PC U_PC(
        .clk(~clk), .rst(reset),
        .en(~stall),
        .NPC(NPC), .PC(PC_out)
    );

    EXT U_EXT(
        .iimm(iimm), .simm(simm), .bimm(bimm),
        .uimm(uimm), .jimm(jimm),
        .EXTOp(EXTOp), .immout(immout)
    );

    RF U_RF(
        .clk(clk), .rst(reset),
        .RFWr(WB_RegWrite),
        .A1(rs1), .A2(rs2), .A3(WB_rd),
        .WD(WD),
        .RD1(RD1), .RD2(RD2),
        .reg_sel(reg_sel),
        .reg_data(reg_data)
    );

    wire [31:0] aluout;
    alu U_alu(
        .A(A), .B(B),
        .ALUOp(EX_ALUOp),
        .C(aluout), .Zero(Zero)
    );

    // =====================================================
    //  流水线寄存器
    // =====================================================

    // --- IF_ID ---
    // stall时保持（en=~stall），branch_flush时清零
    wire [63:0] IF_ID_in;
    assign IF_ID_in[31:0]  = PC_out;
    assign IF_ID_in[63:32] = inst_in;
    assign instr = IF_ID_out[63:32];

    pl_reg #(.WIDTH(64)) IF_ID (
        .clk(~clk), .rst(reset),
        .flush(branch_flush),
        .en(~stall),
        .in(IF_ID_in), .out(IF_ID_out)
    );

    // --- ID_EX ---
    // stall时插入气泡（flush=stall），branch_flush时也清零
    wire [193:0] ID_EX_in;
    assign ID_EX_in[31:0]    = IF_ID_out[31:0];
    assign ID_EX_in[36:32]   = rd;
    assign ID_EX_in[41:37]   = rs1;
    assign ID_EX_in[46:42]   = rs2;
    assign ID_EX_in[78:47]   = immout;
    assign ID_EX_in[110:79]  = RD1;
    assign ID_EX_in[142:111] = RD2;
    assign ID_EX_in[143]     = RegWrite;
    assign ID_EX_in[144]     = ID_MemWrite;
    assign ID_EX_in[149:145] = ALUOp;
    assign ID_EX_in[154:150] = NPCOp;
    assign ID_EX_in[155]     = ALUSrc;
    assign ID_EX_in[158:156] = 3'b000;
    assign ID_EX_in[160:159] = WDSel;
    assign ID_EX_in[161]     = ID_MemRead;
    assign ID_EX_in[193:162] = IF_ID_out[63:32];

    assign EX_pc       = ID_EX_out[31:0];
    assign EX_rd       = ID_EX_out[36:32];
    assign EX_rs1      = ID_EX_out[41:37];
    assign EX_rs2      = ID_EX_out[46:42];
    assign EX_immout   = ID_EX_out[78:47];
    assign EX_RD1      = ID_EX_out[110:79];
    assign EX_RD2      = ID_EX_out[142:111];
    assign EX_RegWrite = ID_EX_out[143];
    assign EX_MemWrite = ID_EX_out[144];
    assign EX_ALUOp    = ID_EX_out[149:145];
    assign EX_ALUSrc   = ID_EX_out[155];
    assign EX_DMType   = ID_EX_out[158:156];
    assign EX_WDSel    = ID_EX_out[160:159];
    assign EX_MemRead  = ID_EX_out[161];

    pl_reg #(.WIDTH(194)) ID_EX (
        .clk(~clk), .rst(reset),
        .flush(stall | branch_flush),
        .en(1'b1),
        .in(ID_EX_in), .out(ID_EX_out)
    );

    // --- EX_MEM ---
    wire [145:0] EX_MEM_in;
    assign EX_MEM_in[31:0]    = EX_pc;
    assign EX_MEM_in[36:32]   = EX_rd;
    assign EX_MEM_in[68:37]   = alu_in2;       // 含旁路的rs2值（sw写入数据）
    assign EX_MEM_in[100:69]  = aluout;
    assign EX_MEM_in[101]     = EX_RegWrite;
    assign EX_MEM_in[102]     = EX_MemWrite;
    assign EX_MEM_in[105:103] = EX_DMType;
    assign EX_MEM_in[107:106] = EX_WDSel;
    assign EX_MEM_in[112:108] = EX_rs2;
    assign EX_MEM_in[113]     = EX_MemRead;
    assign EX_MEM_in[145:114] = ID_EX_out[193:162];

    assign MEM_rd       = EX_MEM_out[36:32];
    assign MEM_RD2      = EX_MEM_out[68:37];
    assign MEM_aluout   = EX_MEM_out[100:69];
    assign MEM_RegWrite = EX_MEM_out[101];
    assign MEM_MemWrite = EX_MEM_out[102];
    assign MEM_DMType   = EX_MEM_out[105:103];
    assign MEM_WDSel    = EX_MEM_out[107:106];
    assign MEM_rs2      = EX_MEM_out[112:108];
    assign MEM_MemRead  = EX_MEM_out[113];

    pl_reg #(.WIDTH(146)) EX_MEM (
        .clk(~clk), .rst(reset),
        .flush(1'b0), .en(1'b1),
        .in(EX_MEM_in), .out(EX_MEM_out)
    );

    // --- MEM_WB ---
    wire [135:0] MEM_WB_in;
    assign MEM_WB_in[31:0]    = EX_MEM_out[31:0];
    assign MEM_WB_in[36:32]   = MEM_rd;
    assign MEM_WB_in[68:37]   = MEM_aluout;
    assign MEM_WB_in[100:69]  = Data_in;
    assign MEM_WB_in[101]     = MEM_RegWrite;
    assign MEM_WB_in[103:102] = MEM_WDSel;
    assign MEM_WB_in[135:104] = EX_MEM_out[145:114];

    assign WB_pc       = MEM_WB_out[31:0];
    assign WB_rd       = MEM_WB_out[36:32];
    assign WB_aluout   = MEM_WB_out[68:37];
    assign WB_MemData  = MEM_WB_out[100:69];
    assign WB_RegWrite = MEM_WB_out[101];
    assign WB_WDSel    = MEM_WB_out[103:102];

    pl_reg #(.WIDTH(136)) MEM_WB (
        .clk(~clk), .rst(reset),
        .flush(1'b0), .en(1'b1),
        .in(MEM_WB_in), .out(MEM_WB_out)
    );


endmodule
