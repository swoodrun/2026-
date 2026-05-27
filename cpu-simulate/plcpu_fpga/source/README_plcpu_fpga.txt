Pipeline CPU FPGA source set

Top module: RVPLCPUSOC_Top

Vivado usage:
1. Add all Verilog files under this source directory, including FPGATop and constraints.
2. Create/replace instruction memory IP named imem. Use the same interface as the single-cycle FPGA project: .a(pc[8:2]) and .spo(instr).
3. Initialize imem with riscv_sidascsorting_fpga.coe in this directory.
4. Set RVPLCPUSOC_Top as the top module.
5. Add constraints/Nexys4DDR_CPU.xdc.

This folder reuses the single-cycle FPGA peripheral files and connects them to the pipeline PLCPU core.
