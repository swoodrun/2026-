# MyCPU - RISC-V Single-Cycle & Pipelined CPU

> 武汉大学 国家网络安全学院 《计算机设计实践》课程项目（2026 春）
>
> 这是计组实验的所有源码和实验报告，可供大家参考

基于 Verilog HDL 实现的 **RISC-V 32I** 处理器，包含**单周期 CPU** 和**五级流水线 CPU** 两套完整设计，均支持 **30 条指令**，并可在 Nexys 4 DDR FPGA 开发板上完成学号排序等 SoC 演示。

## 支持指令集（30 条）

| 类型 | 指令 |
|------|------|
| R-type | `add` `sub` `and` `or` `xor` `sll` `srl` `sra` `slt` `sltu` |
| I-type (算术) | `addi` `andi` `ori` `xori` `slli` `srli` `srai` `slti` `sltiu` |
| I-type (访存) | `lw` |
| I-type (跳转) | `jalr` |
| S-type | `sw` |
| B-type | `beq` `bne` `blt` `bge` `bltu` `bgeu` |
| U-type | `lui` |
| J-type | `jal` |

## 项目结构

```
MyCPU/
├── cpu-simulate/
│   ├── sccpu_sim/          # 单周期 CPU — ModelSim 仿真工程
│   │   ├── source/         #   Verilog 源码
│   │   └── project/        #   ModelSim 工程文件
│   ├── sccpu_fpga/         # 单周期 CPU — Vivado FPGA 工程
│   │   └── source/         #   Verilog 源码 + 约束文件 (XDC)
│   ├── plcpu_sim/          # 流水线 CPU — ModelSim 仿真工程
│   │   ├── source/         #   Verilog 源码
│   │   └── project/        #   ModelSim 工程文件
│   └── plcpu_fpga/         # 流水线 CPU — Vivado FPGA 工程
│       └── source/         #   Verilog 源码 + 约束文件 (XDC)
└── testcode/
    ├── demo/               # 示例测试代码 (14/12 条指令基础版本)
    │   ├── rv32_sc_sim.*   #   单周期 CPU 仿真测试
    │   └── rv32_pl_sim.*   #   流水线 CPU 仿真测试
    └── task/               # 验收测试代码 (30 条指令扩展版本)
        ├── Test_30_Instr.* #   30 条指令功能测试
        ├── riscv_sidascsorting_sim.*  # 学号排序仿真测试
        ├── riscv_sidascsorting_fpga.* # 学号排序 FPGA 测试
        └── pipeline_test/  #   流水线冒险专项测试
            ├── fwd.*       #     数据旁路测试
            ├── jmpfwd0.*   #     跳转 + 旁路测试 0
            ├── jmpfwd1.*   #     跳转 + 旁路测试 1
            └── jmpflush.*  #     分支清除测试
```

## 设计概述

### 单周期 CPU (SCCPU)

经典单周期数据通路，每条指令在一个时钟周期内完成取指、译码、执行、访存、写回全部操作。

**核心模块：**

| 模块 | 文件 | 功能 |
|------|------|------|
| `SCCPU` | `SCCPU.v` | 顶层连线，连接各子模块 |
| `ctrl` | `ctrl.v` | 控制器，根据 opcode/funct3/funct7 生成控制信号 |
| `alu` | `alu.v` | 算术逻辑单元，支持 18 种运算（含 6 种分支比较） |
| `RF` | `RF.v` | 32 x 32-bit 寄存器堆 |
| `PC` | `PC.v` | 程序计数器 |
| `NPC` | `NPC.v` | 下一 PC 计算（PC+4 / Branch / JAL / JALR） |
| `EXT` | `EXT.v` | 立即数扩展（I/S/B/U/J/SHAMT 六种类型） |
| `dm` | `dm.v` | 数据存储器 |
| `im` | `im.v` | 指令存储器 |

### 流水线 CPU (PLCPU)

标准五级流水线（IF → ID → EX → MEM → WB），在单周期基础上新增流水线寄存器与冒险处理逻辑：

**流水线特性：**

- **数据旁路 (Forwarding)**
  - MEM → EX：将 MEM 段 ALU 结果旁路到 EX 段输入
  - WB → EX：将 WB 段写回数据旁路到 EX 段输入
  - WB → MEM：将 WB 段写回数据旁路到 MEM 段（用于连续 `lw` + `sw` 场景）
- **Load-Use 冒险检测**
  - 当 EX 段为 `lw` 且目标寄存器与 ID 段源寄存器冲突时，插入一个气泡（stall IF/ID，flush ID/EX）
- **分支/跳转清除 (Flush)**
  - B-type / `jal` / `jalr` 在 EX 段判定跳转后，清除 IF/ID 和 ID/EX 中的错误指令

**新增模块：**

| 模块 | 文件 | 功能 |
|------|------|------|
| `PLCPU` | `PLCPU.v` | 流水线顶层，包含旁路 / 冒险检测 / flush 逻辑 |
| `pl_reg` | `pl_reg.v` | 参数化流水线寄存器（支持 flush 与 stall 控制） |

## 工具链

| 工具 | 用途 |
|------|------|
| **RARS** | RISC-V 汇编与模拟器，用于编写和调试测试程序 |
| **ModelSim** | RTL 仿真验证 |
| **Vivado** | FPGA 综合、实现与下板 |
| **Nexys 4 DDR** | Xilinx Artix-7 FPGA 开发板 |

## 快速开始

### ModelSim 仿真

1. 打开 ModelSim，加载工程文件：
   - 单周期：`cpu-simulate/sccpu_sim/project/`
   - 流水线：`cpu-simulate/plcpu_sim/project/`
2. 编译所有 Verilog 源文件
3. 仿真顶层 testbench（`sccomp_tb` 或 `plcomp_tb`）
4. 查看波形，验证寄存器和存储器状态

### Vivado FPGA 下板

1. 创建 Vivado 工程，添加 `source/` 目录下所有 `.v` 文件
2. 添加约束文件 `Nexys4DDR_CPU.xdc`
3. 综合 → 实现 → 生成比特流 → 下载至 Nexys 4 DDR 开发板
4. 通过七段数码管和拨码开关观察学号排序结果

## 测试验证

| 测试项 | 测试文件 | 说明 |
|--------|----------|------|
| 30 条指令功能 | `Test_30_Instr.dat` | 逐条验证所有指令正确性 |
| 学号排序（仿真） | `riscv_sidascsorting_sim.dat` | 对学号进行升序排序 |
| 学号排序（FPGA） | `riscv_sidascsorting_fpga.coe` | 在开发板上实现排序并显示 |
| 数据旁路 | `fwd.dat` | 验证 MEM→EX / WB→EX 旁路 |
| 跳转 + 旁路 | `jmpfwd0.dat` / `jmpfwd1.dat` | 跳转与旁路混合场景 |
| 分支清除 | `jmpflush.dat` | 验证分支跳转后的流水线清除 |

## License

本项目仅用于课程学习，请勿直接复制提交。
