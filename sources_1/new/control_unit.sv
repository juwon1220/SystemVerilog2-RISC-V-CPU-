`timescale 1ns / 1ps
`include "define.sv"


module control_unit (
    input  logic [31:0] inst_opcode,
    output logic [ 3:0] alu_control,
    output logic        we,             // reg we
    output logic        dwe,            // ram we
    output logic        alu_src_sel,
    output logic [ 2:0] reg_wdata_sel,
    output logic        branch,
    output logic jal,
    output logic jalr


);
    wire  [6:0] funct7 = inst_opcode[31:25];
    wire  [2:0] funct3 = inst_opcode[14:12];
    wire  [6:0] opcode = inst_opcode[6:0];
    logic [8:0] controls;

    assign {jalr, jal, reg_wdata_sel, alu_src_sel, we, dwe, branch} = controls;

    always_comb begin
        case (opcode)
            `OP_R_TYPE:     controls = 9'b000000100;  // R-type
            `OP_S_TYPE:     controls = 9'b000001010;  // S-type
            `OP_IL_TYPE:    controls = 9'b000011100;  // IL-type, L-type
            `OP_I_TYPE:     controls = 9'b000001100;  // I-type
            `OP_B_TYPE:     controls = 9'b000000001;  // B-type
            `OP_LUI_TYPE:   controls = 9'b000100100;
            `OP_AUIPC_TYPE: controls = 9'b000110100;
            `OP_JAL_TYPE:   controls = 9'b010110100;
            `OP_JALR_TYPE:  controls = 9'b111000100;
            default:        controls = 9'b000000000;
        endcase

    end

    always_comb begin

        case (opcode)
            `OP_R_TYPE: alu_control = {funct7[5], funct3[2:0]};  // R-type
            `OP_S_TYPE: alu_control = `ADD;
            `OP_IL_TYPE: alu_control = `ADD;
            `OP_I_TYPE: begin
                if (funct3 == 3'b101) alu_control = {funct7[5], funct3[2:0]};
                else alu_control = {1'b0, funct3[2:0]};
            end
            `OP_B_TYPE:
            alu_control = {
                1'b0, funct3
            };
            default: alu_control = 4'bx;
        endcase
    end

endmodule
