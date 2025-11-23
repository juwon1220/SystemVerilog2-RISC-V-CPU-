`timescale 1ns / 1ps

module RV32I_TOP(
    input logic clk,
    input logic rst,
    
    input logic [31:0] rom_wdata,
    input logic [9:0] rom_waddr,

    input logic [4:0] reg_addr,
    output logic [31:0] reg_data
);

    
    logic [31:0] inst_raddr;
    logic [31:0] inst_opcode;
    logic [31:0] d_addr, d_wdata, d_rdata;
    logic dwe;
    

    RV32I_Core U_RV32I_CPU(
        .clk(clk),
        .rst(rst),
        .inst_opcode(inst_opcode),
        .d_rdata(d_rdata),
        .inst_raddr(inst_raddr),
        .dwe(dwe),
        .d_addr(d_addr),
        .d_wdata(d_wdata),

        .reg_addr(reg_addr),
        .reg_data(reg_data)
    );

    instruction U_INST_MEM(
        .rom_wdata(rom_wdata),
        .rom_waddr(rom_waddr),
        //.inst_raddr(inst_raddr),

        .inst_raddr(inst_raddr),
        .inst_opcode(inst_opcode)
    );

    data_mem U_DATA_MEM(
        .clk(clk),
        .dwe(dwe),
        .funct3(inst_opcode[14:12]),
        .d_wdata(d_wdata),
        .d_addr(d_addr),
        .d_rdata(d_rdata)
    );

endmodule

module RV32I_Core (
    input logic clk,
    input logic rst,
    input logic [31:0] inst_opcode,
    input logic [31:0] d_rdata,
    output logic [31:0] inst_raddr,
    output logic dwe,
    output logic [31:0] d_addr,
    output logic [31:0] d_wdata,

    input logic [4:0] reg_addr,
    output logic [31:0] reg_data
);
    logic [3:0] alu_control;
    logic we;
    logic alu_src_sel;
    logic [2:0] reg_wdata_sel;
    logic branch;
    logic jal, jalr;

    control_unit U_CU(
        .inst_opcode(inst_opcode),
        .alu_control(alu_control),
        .we(we),    // reg we
        .dwe(dwe),   // ram we
        .alu_src_sel(alu_src_sel),
        .reg_wdata_sel(reg_wdata_sel),
        .branch(branch),
        .jal(jal),
        .jalr(jalr)
    );

    datapath U_DATAPATH(
        .clk(clk),
        .rst(rst),
        .inst_opcode(inst_opcode),
        .alu_control(alu_control),
        .we(we),
        .alu_src_sel(alu_src_sel),
        .inst_raddr(inst_raddr),
        .d_addr(d_addr),
        .d_wdata(d_wdata),
        .d_rdata(d_rdata),
        .reg_wdata_sel(reg_wdata_sel),
        .branch(branch),
        .jal(jal),
        .jalr(jalr),

        .reg_addr(reg_addr),
        .reg_data(reg_data)
    );

endmodule