`timescale 1ns / 1ps

`include "define.sv"

module datapath (
    input logic clk,
    input logic rst,
    input logic [31:0] inst_opcode,
    input logic [3:0] alu_control,
    input logic we,
    input logic alu_src_sel,
    input logic [2:0] reg_wdata_sel,
    input logic [31:0] d_rdata,
    input logic branch,
    input logic jal,
    input logic jalr,
    output logic [31:0] inst_raddr,
    output logic [31:0] d_addr,
    output logic [31:0] d_wdata,

    input  logic [4:0] reg_addr,
    output logic [31:0] reg_data
);

    logic [31:0] w_regfile_rd1, w_regfile_rd2, w_alu_out;
    logic [31:0] w_imm_ext;
    logic [31:0] w_alu_r2;
    logic [31:0] w_reg_wdata;
    logic pc_sel, b_taken;
    logic [31:0] w_pc_mux_out;
    logic [31:0] w_pc_next;
    logic [31:0] w_pc_next_0;
    logic [31:0] w_pc_next_1;
    logic [31:0] w_pc_rs1;

    assign d_addr  = w_alu_out;
    assign d_wdata = w_regfile_rd2;
    assign pc_sel  = (branch & b_taken)|jal|jalr;



    register_file U_REGISTER_FILE (
        .clk(clk),
        .ra1(inst_opcode[19:15]),
        .ra2(inst_opcode[24:20]),
        .wa(inst_opcode[11:7]),
        .we(we),
        .wdata(w_reg_wdata),
        .rd1(w_regfile_rd1),
        .rd2(w_regfile_rd2),

        .reg_addr(reg_addr),
        .reg_data(reg_data)
    );

    ALU U_ALU (
        .a(w_regfile_rd1),
        .b(w_alu_r2),
        .alu_control(alu_control),
        .alu_out(w_alu_out),
        .b_taken(b_taken)
    );

    mux_2x1 U_ALU_SRC_MUX (
        .sel(alu_src_sel),
        .a(w_regfile_rd2),
        .b(w_imm_ext),
        .mux_out(w_alu_r2)
    );

    extend U_EXTEND (
        .inst_opcode(inst_opcode),
        .imm_ext(w_imm_ext)
    );

    mux_5x1 U_MUX_5x1(
        .sel(reg_wdata_sel),
        .x0(w_alu_out),
        .x1(d_rdata),
        .x2(w_imm_ext),
        .x3(w_pc_next_1),
        .x4(w_pc_next_0),
        .mux_out(w_reg_wdata)
    );

    mux_2x1 U_PC_MUX (
        .sel(pc_sel),
        .a(w_pc_next_0), 
        .b(w_pc_next_1), 
        .mux_out(w_pc_next) 
    );

    mux_2x1 U_PC_OR_RS1 (
        .sel(jalr),
        .a(inst_raddr), 
        .b(w_regfile_rd1), 
        .mux_out(w_pc_rs1)
    );
    adder U_PC_4_ADDER (
        .a(inst_raddr),
        .b(32'd4),
        .adder_out(w_pc_next_0)
    );

    program_counter U_PC (
        .clk(clk),
        .rst(rst),
        .pc_next(w_pc_next),
        .pc(inst_raddr)
    );

    adder U_PC_IMM_ADDER (
        .a(w_imm_ext),
        .b(w_pc_rs1),
        .adder_out(w_pc_next_1)
    );


endmodule






module program_counter (
    input logic clk,
    input logic rst,
    input logic [31:0] pc_next,
    output logic [31:0] pc
);
    register U_PC_REG (
        .clk(clk),
        .rst(rst),
        .d  (pc_next),
        .q  (pc)
    );
endmodule

module register (
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] d,
    output logic [31:0] q
);
    always_ff @(posedge clk, posedge rst) begin : blockName
        if (rst) begin
            q <= 0;
        end else begin
            q <= d;
        end
    end

endmodule

module register_file (
    input  logic        clk,
    input  logic [ 4:0] ra1,
    input  logic [ 4:0] ra2,
    input  logic [ 4:0] wa,
    input  logic        we,
    input  logic [31:0] wdata,
    output logic [31:0] rd1,
    output logic [31:0] rd2,
    
    input  logic [4:0] reg_addr,
    output logic [31:0] reg_data
);

    logic [31:0] reg_file[0:31];  // 32bit 32개 주소.

    always_comb begin
        reg_data = reg_file[reg_addr];
    end    

    initial begin
        for (int i = 0; i < 32; i = i + 1) begin
            reg_file[i] = i;
        end
        //reg_file[30] = 32'hffff_ffff;
        //reg_file[31] = 32'b1110_0001_1101_0001_0010_0101_0111_0010;
    end

    assign rd1 = (ra1 != 0) ? reg_file[ra1] : 0;
    assign rd2 = (ra2 != 0) ? reg_file[ra2] : 0;

    always_ff @(posedge clk) begin : blockName
        if (we) begin
            reg_file[wa] <= wdata;
        end
    end

endmodule

module ALU (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic [ 3:0] alu_control,
    output logic [31:0] alu_out,
    output logic        b_taken
);


    always_comb begin
        case (alu_control)
            `ADD: alu_out = a + b;
            `SUB: alu_out = a - b;
            //`SLL:     alu_out = a << b;
            `SLL:
            alu_out = a << b[4:0];    // 어차피 a가 32bit라서 31까지밖에 못 미니깐
            //`SRL:     alu_out = a >> b;
            `SRL: alu_out = a >> b[4:0];  // 0으로 extend
            //`SRA:     alu_out = a >>> b;
            `SRA: alu_out = $signed(a) >> b[4:0];  // [31]로 extend

            `SLT:  alu_out = ($signed(a) < $signed(b)) ? 32'h1 : 32'h0;
            `SLTU: alu_out = (a < b) ? 32'h1 : 32'h0;

            `XOR:    alu_out = a ^ b;
            `OR:     alu_out = a | b;
            `AND:    alu_out = a & b;
            default: alu_out = 32'bx;
        endcase
    end

    // branch
    always_comb begin : blockName
        case (alu_control[2:0])
            `BEQ:  b_taken = ($signed(a) == $signed(b));
            `BNE:  b_taken = ($signed(a) != $signed(b));
            `BLT:  b_taken = ($signed(a) < $signed(b));
            `BGE:  b_taken = ($signed(a) >= $signed(b));
            `BLTU: b_taken = ($unsigned(a) < $unsigned(b));
            `BGEU: b_taken = ($unsigned(a) >= $unsigned(b));

            default:
            b_taken = 1'b0;  // 기본적으로는 pc가 4씩 증가하도록
        endcase
    end

endmodule

module extend (
    input  logic [31:0] inst_opcode,
    output logic [31:0] imm_ext
);
    wire [6:0] opcode = inst_opcode[6:0];

    always_comb begin : blockName
        case (opcode)
            `OP_R_TYPE: imm_ext = 32'bx;

            `OP_S_TYPE: begin
                imm_ext = {
                    {20{inst_opcode[31]}}, inst_opcode[31:25], inst_opcode[11:7]
                };
                // case (inst_opcode[14:12])
                //     000: imm_ext = {{20{inst_opcode[31]}}, inst_opcode[31:25], inst_opcode[11:7]};  // 교수님 이렇게 함
                //     001: imm_ext = {{4{inst_opcode[31]}}, inst_opcode[31:25], inst_opcode[11:7]};  // 교수님 이렇게 함
                //     010: begin
                //         //`OP_S_TYPE: imm_ext = {20'b0, inst_opcode[31:25], inst_opcode[11:7]};
                //         imm_ext = {{20{inst_opcode[31]}}, inst_opcode[31:25], inst_opcode[11:7]};  // 교수님 이렇게 함
                //     end
                //     default: 
                // endcase

            end
            `OP_IL_TYPE: imm_ext = {{20{inst_opcode[31]}}, inst_opcode[31:20]};

            `OP_I_TYPE: begin

                if (inst_opcode[14:12] == 3'b011)
                    imm_ext = {20'b0, inst_opcode[31:20]};
                else imm_ext = {{20{inst_opcode[31]}}, inst_opcode[31:20]};

            end
            `OP_B_TYPE:
            imm_ext = {
                {19{inst_opcode[31]}},
                inst_opcode[31],
                inst_opcode[7],
                inst_opcode[30:25],
                inst_opcode[11:8],
                1'b0
            };
            `OP_LUI_TYPE: imm_ext = {inst_opcode[31:12], 12'b0};
            `OP_AUIPC_TYPE: imm_ext = {inst_opcode[31:12], 12'b0};
            `OP_JAL_TYPE:   imm_ext = {{11{inst_opcode[31]}},inst_opcode[31],inst_opcode[19:12], inst_opcode[20], inst_opcode[30:21], 1'b0};
            `OP_JALR_TYPE:  imm_ext = {{20{inst_opcode[31]}},inst_opcode[31:20]};

            default: imm_ext = 32'bx;
        endcase
    end

endmodule



module mux_2x1 (
    input  logic        sel,
    input  logic [31:0] a, 
    input  logic [31:0] b,   
    output logic [31:0] mux_out  
);

    assign mux_out = (sel) ? b : a;


endmodule


module adder (
    input  logic [31:0] a,
    input  logic [31:0] b,
    output logic [31:0] adder_out
);
    assign adder_out = a + b;

endmodule





module mux_5x1 (
    input  logic [ 2:0] sel,
    input  logic [31:0] x0,
    input  logic [31:0] x1,
    input  logic [31:0] x2,
    input  logic [31:0] x3,
    input  logic [31:0] x4,
    output logic [31:0] mux_out  // to ALU R2
);

    assign mux_out = (sel==3'b000) ? x0 : (sel==3'b001) ? x1 : (sel==3'b010) ? x2 : (sel==3'b011) ? x3 :(sel==3'b100) ? x4 : x0;


endmodule
