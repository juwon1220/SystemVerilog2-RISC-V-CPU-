`timescale 1ns / 1ps

`include "define.sv"

module data_mem(
    input logic clk,
    input logic dwe,
    input logic [2:0] funct3,
    input logic [31:0] d_wdata,
    input logic [31:0] d_addr,
    output logic [31:0] d_rdata
);

    logic [31:0] ram [0:15];

    always_ff @(posedge clk) begin
        if (dwe) begin
            case (funct3)
                `SB: begin // SB
                    case (d_addr[1:0])
                        2'b00: ram[d_addr[31:2]][7:0]   <= d_wdata[7:0];
                        2'b01: ram[d_addr[31:2]][15:8]  <= d_wdata[7:0];
                        2'b10: ram[d_addr[31:2]][23:16] <= d_wdata[7:0];
                        2'b11: ram[d_addr[31:2]][31:24] <= d_wdata[7:0];
                    endcase
                end
                `SH: begin // SH
                    case (d_addr[1])
                        1'b0: ram[d_addr[31:2]][15:0]  <= d_wdata[15:0];
                        1'b1: ram[d_addr[31:2]][31:16] <= d_wdata[15:0];
                    endcase
                end
                `SW: begin // SW
                    ram[d_addr[31:2]] <= d_wdata;
                end
                default: ram[d_addr[31:2]] <= d_wdata;
            endcase
        end
    end

    always_comb begin
        case (funct3)
            `LB : begin
                case (d_addr[1:0])
                    2'b00: d_rdata = {{24{ram[d_addr][7]}}, ram[d_addr[31:2]][7:0]};
                    2'b01: d_rdata = {{24{ram[d_addr][7]}}, ram[d_addr[31:2]][15:8]};
                    2'b10: d_rdata = {{24{ram[d_addr][7]}}, ram[d_addr[31:2]][23:16]};
                    2'b11: d_rdata = {{24{ram[d_addr][7]}}, ram[d_addr[31:2]][31:24]};
                endcase
            end
            `LH : begin
                case (d_addr[1])
                    1'b0: d_rdata = {{16{ram[d_addr][15]}}, ram[{d_addr[31:2]}][15:0]};
                    1'b1: d_rdata = {{16{ram[d_addr][15]}}, ram[{d_addr[31:2]}][31:16]};
                endcase
            end
            `LW : d_rdata = ram[d_addr[31:2]];
            `LBU : begin
                case (d_addr[1:0])
                    2'b00: d_rdata = {24'b0, ram[d_addr[31:2]][7:0]};
                    2'b01: d_rdata = {24'b0, ram[d_addr[31:2]][15:8]};
                    2'b10: d_rdata = {24'b0, ram[d_addr[31:2]][23:16]};
                    2'b11: d_rdata = {24'b0, ram[d_addr[31:2]][31:24]};
                endcase
            end
            `LHU : begin
                case (d_addr[1])
                    1'b0: d_rdata = {16'b0, ram[{d_addr[31:2]}][15:0]};
                    1'b1: d_rdata = {16'b0, ram[{d_addr[31:2]}][31:16]};
                endcase
            end
            default: d_rdata = ram[d_addr[31:2]];
        endcase
    end
endmodule
