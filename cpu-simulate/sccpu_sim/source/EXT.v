`include "ctrl_encode_def.v"
module EXT( 
    input	[11:0]			iimm, //instr[31:20], 12 bits
	input	[11:0]			simm, //instr[31:25, 11:7], 12 bits
	input	[11:0]			bimm, //instr[31], instr[7], instr[30:25], instr[11:8], 12 bits
	input	[19:0]			uimm, //U type
	input	[19:0]			jimm, //J type
	input	[5:0]			EXTOp,

	output	reg [31:0] 	    immout
	);

// RISC-V的slli/srli/srai指令编码中，instr[31:20]的低5位是移位量shamt，高7位是功能码。
// 如果按普通I-type做符号扩展（{{20{iimm[11]}}, iimm[11:0]}），imm[11:5]的功能码会被当作立即数的高位
// 产生一个远大于31的值作为移位量，导致移位结果完全错误。因此必须只取iimm[4:0]并零扩展
always  @(*)
	 case (EXTOp)
		`EXT_CTRL_ITYPE_SHAMT:  immout <= {27'b0, iimm[4:0]};              // slli/srli/srai: 只取shamt[4:0] ★新增 
		`EXT_CTRL_ITYPE:	    immout <= {{20{iimm[11]}}, iimm[11:0]};     // I-type符号扩展
		`EXT_CTRL_STYPE:	    immout <= {{20{simm[11]}}, simm[11:0]};     // S-type符号扩展
		`EXT_CTRL_BTYPE:        immout <= {{19{bimm[11]}}, bimm[11:0], 1'b0}; // B-type符号扩展，末位补0
		`EXT_CTRL_UTYPE:	    immout <= {uimm[19:0], 12'b0};              // U-type高20位
		`EXT_CTRL_JTYPE:	    immout <= {{11{jimm[19]}}, jimm[19:0], 1'b0}; // J-type符号扩展，末位补0
		default:	            immout <= 32'b0;
	 endcase
       
endmodule