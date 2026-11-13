module rv32ip(
    input clock,
    input reset,
    input en,
    output [31:0] imemaddr,
    input [31:0] imemdataout,
    output imemclk,
    output [31:0] dmemaddr,
    input [31:0] dmemdataout,
    output [31:0] dmemdatain,
    output dmemrdclk,
    output dmemwrclk,
    output [2:0] dmemop,
    output dmemwe,
    output [31:0] dbgdata
);
    wire stallIF, stallID, stallEX, stallMEM, stallWB;
    wire flushIF, flushID, flushEX, pcsrc, loaduse;
    wire [31:0] IF_pc, IF_nextpc;

    wire [31:0] ID_pc, ID_instr, ID_imm, ID_rs1data, ID_rs2data;
    wire [6:0] ID_op;
    wire [4:0] ID_rs1, ID_rs2, ID_rd;
    wire [2:0] ID_extop, ID_branch, ID_memop;
    wire [3:0] ID_aluctr;
    wire [1:0] ID_alubsrc;
    wire ID_aluasrc, ID_memwr, ID_regwr, ID_memtoreg;
    wire ID_uses_rs1, ID_uses_rs2;

    wire [31:0] EX_pc, EX_imm, EX_rs1data, EX_rs2data;
    wire [31:0] EX_forwarda, EX_forwardb, EX_dataa, EX_datab, EX_aluresult;
    wire [31:0] EX_targetsum, EX_target;
    wire [4:0] EX_rs1, EX_rs2, EX_rd;
    wire [2:0] EX_branch, EX_memop;
    wire [3:0] EX_aluctr;
    wire [1:0] EX_alubsrc;
    wire EX_aluasrc, EX_memwr, EX_regwr, EX_memtoreg;
    wire EX_uses_rs1, EX_uses_rs2, EX_zero, EX_less;
    wire EX_taken, EX_pcbsrc;

    wire [31:0] MEM_aluresult, MEM_rs2data;
    wire [4:0] MEM_rd;
    wire [2:0] MEM_memop;
    wire MEM_memwr, MEM_regwr, MEM_memtoreg;

    wire [31:0] WB_aluresult, WB_memout, WB_result;
    wire [4:0] WB_rd;
    wire WB_regwr, WB_memtoreg;

    // IF
    assign IF_nextpc = pcsrc ? EX_target : IF_pc + 32'd4;
    assign imemaddr = IF_pc;
    assign imemclk = clock;
    assign dbgdata = IF_pc;

    preg pc_reg(
        .clock(clock), .reset(reset), .stall(stallIF), .flush(1'b0),
        .din(IF_nextpc), .dout(IF_pc)
    );

    preg #(.WIDTH(64)) if_id(
        .clock(clock), .reset(reset), .stall(stallID), .flush(flushIF),
        .din({IF_pc, imemdataout}), .dout({ID_pc, ID_instr})
    );

    // ID
    reg [31:0] instr;
    always @(*)
        instr = ID_instr;
    assign ID_op = ID_instr[6:0];
    assign ID_rs1 = ID_instr[19:15];
    assign ID_rs2 = ID_instr[24:20];
    assign ID_rd = ID_instr[11:7];
    assign ID_uses_rs1 = (ID_op == 7'b0110011) || (ID_op == 7'b0010011) ||
                         (ID_op == 7'b0000011) || (ID_op == 7'b0100011) ||
                         (ID_op == 7'b1100011) || (ID_op == 7'b1100111);
    assign ID_uses_rs2 = (ID_op == 7'b0110011) || (ID_op == 7'b0100011) ||
                         (ID_op == 7'b1100011);

    ctrl myctrl(
        .op(ID_op), .func3(ID_instr[14:12]), .func7(ID_instr[31:25]),
        .extop(ID_extop), .regwr(ID_regwr),
        .aluasrc(ID_aluasrc), .alubsrc(ID_alubsrc), .aluctr(ID_aluctr),
        .branch(ID_branch), .memtoreg(ID_memtoreg),
        .memwr(ID_memwr), .memop(ID_memop)
    );

    regfile myregfile(
        .ra(ID_rs1), .rb(ID_rs2), .rw(WB_rd), .wrdata(WB_result),
        .regwr(WB_regwr && en && !reset), .wrclk(clock),
        .outa(ID_rs1data), .outb(ID_rs2data)
    );

    immext myimmext(
        .instr(ID_instr), .extop(ID_extop), .imm(ID_imm)
    );

    preg #(.WIDTH(97)) id_ex(
        .clock(clock), .reset(reset), .stall(stallEX), .flush(flushID),
        .din({ID_pc, ID_imm, ID_rs1, ID_rs2, ID_rd,
              ID_uses_rs1, ID_uses_rs2, ID_branch, ID_aluasrc, ID_alubsrc,
              ID_aluctr, ID_memop, ID_memwr, ID_regwr, ID_memtoreg}),
        .dout({EX_pc, EX_imm, EX_rs1, EX_rs2, EX_rd,
               EX_uses_rs1, EX_uses_rs2, EX_branch, EX_aluasrc, EX_alubsrc,
               EX_aluctr, EX_memop, EX_memwr, EX_regwr, EX_memtoreg})
    );

    preg #(.WIDTH(64)) id_ex_data(
        .clock(clock), .reset(reset), .stall(!en), .flush(flushID),
        .din(stallEX ? {EX_forwarda, EX_forwardb} : {ID_rs1data, ID_rs2data}),
        .dout({EX_rs1data, EX_rs2data})
    );

    // EX
    forwarding myforwarding(
        .EX_rs1(EX_rs1), .EX_rs2(EX_rs2),
        .EX_uses_rs1(EX_uses_rs1), .EX_uses_rs2(EX_uses_rs2),
        .EX_rs1data(EX_rs1data), .EX_rs2data(EX_rs2data),
        .MEM_rd(MEM_rd), .MEM_regwr(MEM_regwr),
        .MEM_memtoreg(MEM_memtoreg), .MEM_aluresult(MEM_aluresult),
        .WB_rd(WB_rd), .WB_regwr(WB_regwr), .WB_result(WB_result),
        .rs1data(EX_forwarda), .rs2data(EX_forwardb), .loaduse(loaduse)
    );

    assign EX_dataa = EX_aluasrc ? EX_pc : EX_forwarda;
    assign EX_datab = (EX_alubsrc == 2'b00) ? EX_forwardb :
                      (EX_alubsrc == 2'b01) ? EX_imm : 32'd4;

    alu myalu(
        .dataa(EX_dataa), .datab(EX_datab), .aluctr(EX_aluctr),
        .less(EX_less), .zero(EX_zero), .aluresult(EX_aluresult)
    );

    bandj mybandj(
        .branch(EX_branch), .zero(EX_zero), .less(EX_less),
        .pcasrc(EX_taken), .pcbsrc(EX_pcbsrc)
    );

    assign EX_targetsum = (EX_pcbsrc ? EX_forwarda : EX_pc) + EX_imm;
    assign EX_target = EX_pcbsrc ? {EX_targetsum[31:1], 1'b0} : EX_targetsum;

    hazard myhazard(
        .en(en), .loaduse(loaduse), .branch_taken(EX_taken),
        .stallIF(stallIF), .stallID(stallID), .stallEX(stallEX),
        .stallMEM(stallMEM), .stallWB(stallWB),
        .flushIF(flushIF), .flushID(flushID), .flushEX(flushEX), .pcsrc(pcsrc)
    );

    preg #(.WIDTH(75)) ex_mem(
        .clock(clock), .reset(reset), .stall(stallMEM), .flush(flushEX),
        .din({EX_aluresult, EX_forwardb, EX_rd, EX_memop,
              EX_memwr, EX_regwr, EX_memtoreg}),
        .dout({MEM_aluresult, MEM_rs2data, MEM_rd, MEM_memop,
               MEM_memwr, MEM_regwr, MEM_memtoreg})
    );

    // MEM
    assign dmemaddr = MEM_aluresult;
    assign dmemdatain = MEM_rs2data;
    assign dmemop = MEM_memop;
    assign dmemwe = MEM_memwr && en && !reset;
    assign dmemrdclk = clock;
    assign dmemwrclk = ~clock;

    preg #(.WIDTH(71)) mem_wb(
        .clock(clock), .reset(reset), .stall(stallWB), .flush(1'b0),
        .din({MEM_aluresult, dmemdataout, MEM_rd, MEM_regwr, MEM_memtoreg}),
        .dout({WB_aluresult, WB_memout, WB_rd, WB_regwr, WB_memtoreg})
    );

    // WB
    assign WB_result = WB_memtoreg ? WB_memout : WB_aluresult;
endmodule

module regfile(
    input  [4:0]  ra,
    input  [4:0]  rb,
	input  [4:0]  rw,
	input  [31:0] wrdata,
	input  regwr,
	input  wrclk,
	output [31:0] outa,
	output [31:0] outb
	);
	
	//The regfile
	reg [31:0] regs[31:0];	
	
    //read
	assign outa = ra == 5'd0 ? 32'd0 : regs[ra];
    assign outb = rb == 5'd0 ? 32'd0 : regs[rb];

    //write
    always @(posedge wrclk)
        if (regwr && rw!=5'd0) begin
            regs[rw] <= wrdata;
        end
	
endmodule

module immext(
	input [31:0] instr,
	input [2:0] extop,
	output reg [31:0] imm
);

	wire [31:0] immI, immU, immS, immB, immJ;
	assign immI = {{20{instr[31]}}, instr[31:20]};
	assign immU = {instr[31:12], 12'b0};
	assign immS = {{20{instr[31]}}, instr[31:25], instr[11:7]};
	assign immB = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
	assign immJ = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};

	always @(*)
		case (extop)
			3'b000: imm = immI;
			3'b001: imm = immU;
			3'b010: imm = immS;
			3'b011: imm = immB;
			3'b100: imm = immJ;
			default: imm = 32'd0;
		endcase

endmodule

module alu(
	input [31:0] dataa,
	input [31:0] datab,
	input [3:0]  aluctr,
	output less,
	output zero,
	output reg [31:0] aluresult
);

    always @(*) begin
        casez (aluctr)
            4'b0000: aluresult = dataa + datab;
            4'b1000: aluresult = dataa - datab;
            4'b?001: aluresult = dataa << datab[4:0];
            4'b0010: aluresult = $signed(dataa) < $signed(datab);
            4'b1010: aluresult = $unsigned(dataa) < $unsigned(datab);
            4'b?011: aluresult = datab;
            4'b?100: aluresult = dataa ^ datab;
            4'b0101: aluresult = dataa >> datab[4:0];
            4'b1101: aluresult = $signed(dataa) >>> datab[4:0];
            4'b?110: aluresult = dataa | datab;
            4'b?111: aluresult = dataa & datab;
        endcase
    end
    
    assign less = aluresult[0];
    assign zero = aluctr[2:0]==3'b010 ? dataa == datab : aluresult == 32'b0;

endmodule

module bandj(
	input [2:0]	branch,
	input 		zero,
	input 		less,
	output reg	pcasrc,
	output reg	pcbsrc
);

	always @(*) begin
		pcasrc = 1'b0;
		pcbsrc = 1'b1;
		case (branch)
			3'b000: begin pcasrc = 1'b0; pcbsrc = 1'b0; end
			3'b001: begin pcasrc = 1'b1; pcbsrc = 1'b0; end
			3'b010: begin pcasrc = 1'b1; pcbsrc = 1'b1; end
			3'b100: begin pcasrc = zero; pcbsrc = 1'b0; end
			3'b101: begin pcasrc = ~zero; pcbsrc = 1'b0; end
			3'b110: begin pcasrc = less; pcbsrc = 1'b0; end
			3'b111: begin pcasrc = ~less; pcbsrc = 1'b0; end
			default: begin pcasrc = 1'b0; pcbsrc = 1'b0; end
		endcase
	end

endmodule

module ctrl(
	input  [6:0] 	op,
	input  [2:0] 	func3,
	input  [6:0] 	func7,
	output reg [2:0] extop,
	output reg		 regwr,
	output reg 		 aluasrc,
	output reg [1:0] alubsrc,
	output reg [3:0] aluctr,
	output reg [2:0] branch,
	output reg 		 memtoreg,
	output reg 		 memwr,
	output reg [2:0] memop
);

	always @(*) begin
		extop    = 3'b000;
		regwr    = 1'b0;
		aluasrc  = 1'b0;
		alubsrc  = 2'b00;
		aluctr   = 4'b0000;
		branch   = 3'b000;
		memtoreg = 1'b0;
		memwr    = 1'b0;
		memop    = 3'b000;
		case (op)
			7'b0110011: begin					// R-op
				regwr = 1'b1;
				case (func3)
					3'b000: aluctr = {func7[5], 3'b000};
					3'b001: aluctr = 4'b0001;
					3'b010: aluctr = 4'b0010;
					3'b011: aluctr = 4'b1010;
					3'b100: aluctr = 4'b0100;
					3'b101: aluctr = {func7[5], 3'b101};
					3'b110: aluctr = 4'b0110;
					3'b111: aluctr = 4'b0111;
				endcase
			end
			7'b0010011: begin					// I-op
				regwr   = 1'b1;
				alubsrc = 2'b01;
				case (func3)
					3'b000: aluctr = 4'b0000;
					3'b001: aluctr = 4'b0001;
					3'b010: aluctr = 4'b0010;
					3'b011: aluctr = 4'b1010;
					3'b100: aluctr = 4'b0100;
					3'b101: aluctr = {func7[5], 3'b101};
					3'b110: aluctr = 4'b0110;
					3'b111: aluctr = 4'b0111;
				endcase
			end
			7'b0000011: begin					// I-load
				regwr    = 1'b1;
				alubsrc  = 2'b01;
				memtoreg = 1'b1;
				memop    = func3;
			end
			7'b0100011: begin					// S-store
				extop   = 3'b010;
				alubsrc = 2'b01;
				memwr   = 1'b1;
				memop   = func3;
			end
			7'b1100011: begin					// B-branch
				extop   = 3'b011;
				case (func3)
					3'b000: begin branch = 3'b100; aluctr = 4'b1000; end // BEQ
					3'b001: begin branch = 3'b101; aluctr = 4'b1000; end // BNE
					3'b100: begin branch = 3'b110; aluctr = 4'b0010; end // BLT
					3'b101: begin branch = 3'b111; aluctr = 4'b0010; end // BGE
					3'b110: begin branch = 3'b110; aluctr = 4'b1010; end // BLTU
					3'b111: begin branch = 3'b111; aluctr = 4'b1010; end // BGEU
				endcase
			end
			7'b1101111: begin					// J-jal
				extop   = 3'b100;
				regwr   = 1'b1;
				aluasrc = 1'b1;
				alubsrc = 2'b10;
				branch  = 3'b001;
			end
			7'b1100111: begin					// I-jalr
				regwr   = 1'b1;
				aluasrc = 1'b1;
				alubsrc = 2'b10;
				branch  = 3'b010;
			end
			7'b0110111: begin					// U-lui
				extop   = 3'b001;
				regwr   = 1'b1;
				alubsrc = 2'b01;
				aluctr  = 4'b0011;
			end
			7'b0010111: begin					// U-auipc
				extop   = 3'b001;
				regwr   = 1'b1;
				aluasrc = 1'b1;
				alubsrc = 2'b01;
			end
		endcase
	end

endmodule

module preg #(
    parameter WIDTH = 32
)(
    input wire clock,
    input wire reset,
    input wire stall,
    input wire flush,
    input wire [WIDTH-1:0] din,
    output reg [WIDTH-1:0] dout
);
    always @(negedge clock) begin
        if (reset)
            dout <= {WIDTH{1'b0}};
        else if (!stall) begin
            if (flush)
                dout <= {WIDTH{1'b0}};
            else
                dout <= din;
        end
    end
endmodule

module forwarding(
    input wire [4:0] EX_rs1,
    input wire [4:0] EX_rs2,
    input wire EX_uses_rs1,
    input wire EX_uses_rs2,
    input wire [31:0] EX_rs1data,
    input wire [31:0] EX_rs2data,
    input wire [4:0] MEM_rd,
    input wire MEM_regwr,
    input wire MEM_memtoreg,
    input wire [31:0] MEM_aluresult,
    input wire [4:0] WB_rd,
    input wire WB_regwr,
    input wire [31:0] WB_result,
    output wire [31:0] rs1data,
    output wire [31:0] rs2data,
    output wire loaduse
);
    wire mem_rs1, mem_rs2, wb_rs1, wb_rs2;

    assign mem_rs1 = EX_uses_rs1 && MEM_regwr && (MEM_rd != 5'd0) && (MEM_rd == EX_rs1);
    assign mem_rs2 = EX_uses_rs2 && MEM_regwr && (MEM_rd != 5'd0) && (MEM_rd == EX_rs2);
    assign wb_rs1 = EX_uses_rs1 && WB_regwr && (WB_rd != 5'd0) && (WB_rd == EX_rs1);
    assign wb_rs2 = EX_uses_rs2 && WB_regwr && (WB_rd != 5'd0) && (WB_rd == EX_rs2);

    assign rs1data = (EX_rs1 == 5'd0) ? 32'd0 :
                     mem_rs1 ? (MEM_memtoreg ? EX_rs1data : MEM_aluresult) :
                     wb_rs1 ? WB_result : EX_rs1data;
    assign rs2data = (EX_rs2 == 5'd0) ? 32'd0 :
                     mem_rs2 ? (MEM_memtoreg ? EX_rs2data : MEM_aluresult) :
                     wb_rs2 ? WB_result : EX_rs2data;
    assign loaduse = MEM_memtoreg && (mem_rs1 || mem_rs2);
endmodule

module hazard(
    input wire en,
    input wire loaduse,
    input wire branch_taken,
    output wire stallIF,
    output wire stallID,
    output wire stallEX,
    output wire stallMEM,
    output wire stallWB,
    output wire flushIF,
    output wire flushID,
    output wire flushEX,
    output wire pcsrc
);
    assign stallIF = !en || loaduse;
    assign stallID = !en || loaduse;
    assign stallEX = !en || loaduse;
    assign stallMEM = !en;
    assign stallWB = !en;
    assign pcsrc = en && !loaduse && branch_taken;
    assign flushIF = pcsrc;
    assign flushID = pcsrc;
    assign flushEX = en && loaduse;
endmodule

