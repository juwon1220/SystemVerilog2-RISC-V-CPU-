`timescale 1ns / 1ps

`include "define.sv"

interface RV32I_interface;
    logic clk;
    logic rst;
    logic [31:0] rom_wdata;
    logic [9:0]  rom_waddr;
    logic [4:0] reg_addr;
    logic [31:0] reg_data;
endinterface

class transaction;
    rand bit [4:0] rs1;
    rand bit [4:0] rs2;
    rand bit [4:0] rd;
    logic [31:0] rs1_data;
    logic [31:0] rs2_data;
    logic [31:0] rd_data;
    rand bit [3:0] funct; // {funct7[6],funct3}
    bit [9:0] next_rom_waddr;



    // 1
    constraint rd_fixed {
        rd == 31;  
    }
    constraint rs_not31 {
        rs1 != 31;   
        rs2 != 31;  
    }
    constraint funct_value{
        funct dist{
            0:=  0,//
            8:=  0,//
            1:=  0,//
            2:=  1,
            3:=  1,
            4:=  1,
            5:=  1,
            13:= 1,
            6:=  0,//
            7:=  1
        };
    }

    // 2
    // constraint rd_not_zero {
    //     rd > 0;
    // }
    // constraint funct_value{
    //     funct dist{
    //         0:=  1,//
    //         8:=  1,//
    //         1:=  1,//
    //         2:=  0,
    //         3:=  0,
    //         4:=  0,
    //         5:=  0,
    //         13:= 0,
    //         6:=  1,//
    //         7:=  0
    //     };
    // }


    task display(string name_s);
        $display("%t, [%s] rs1 = %d, rs2 = %d, rd = %d", $time, name_s, rs1, rs2, rd);
        $display("         rs1_data = %8x, rs2_data = %8x, rd_data = %8x", rs1_data, rs2_data, rd_data);
        $display("         funct = %4b, next_rom_waddr = %d",funct, next_rom_waddr);
        $display(" ");

    endtask  //display

endclass  //transaction

class generator;

    transaction trans;
    mailbox #(transaction) gen2drv_mbox;
    event gen_next_event;

    int total_count;

    function new(mailbox#(transaction) gen2drv_mbox, event gen_next_event);
        this.gen2drv_mbox   = gen2drv_mbox;
        this.gen_next_event = gen_next_event;
    endfunction  //new()

    task run(int run_count);
            trans = new();  // 이거 repeat 안으로 넣으면 next_rom_waddr가 자꾸 0으로 초기화되네 ㄷㄷ ///////////////////
        repeat (run_count) begin
            $display("%3d th test",total_count);
            total_count++;
            //gen2drv_mbox.get(trans);
            assert (trans.randomize())
            else $error("[GEN] randomize() error!!");


            //trans.funct = 4'b0; // 일단 add만
            


            gen2drv_mbox.put(trans);
            trans.display("GEN");
            @(gen_next_event);

        end
    endtask  //run

endclass  //generator

class driver;

    virtual RV32I_interface RV_if;
    transaction trans;

    event gen_next_event;
    event mon_next_event;
    mailbox #(transaction) gen2drv_mbox;
    mailbox #(transaction) drv2scb_mbox;
    mailbox #(transaction) drv2mon_mbox;

    function new(mailbox#(transaction) gen2drv_mbox,
                 mailbox#(transaction) drv2scb_mbox, mailbox #(transaction) drv2mon_mbox,
                 virtual RV32I_interface RV_if, event mon_next_event);
        this.gen2drv_mbox = gen2drv_mbox;
        this.drv2scb_mbox = drv2scb_mbox;
        this.drv2mon_mbox = drv2mon_mbox;
        this.RV_if = RV_if;
        this.mon_next_event = mon_next_event;

    endfunction 

    task rom_in;
        RV_if.rom_wdata = {{1'b0,trans.funct[3],5'b0},trans.rs2, trans.rs1, trans.funct[2:0], trans.rd, {`OP_R_TYPE}};
        RV_if.rom_waddr = trans.next_rom_waddr;
    endtask


    task reset();
        RV_if.clk = 0;
        RV_if.rst = 1;
        repeat (2) @(negedge RV_if.clk);
        RV_if.rst = 0;
        trans.next_rom_waddr = 2;
        $display("[DRV] reset done!");
    endtask  //reset

    task run();
        forever begin
            #1;
            gen2drv_mbox.get(trans);
            
            RV_if.reg_addr = trans.rs1;
            #1;
            trans.rs1_data = RV_if.reg_data;
            RV_if.reg_addr = trans.rs2;
            #1;
            trans.rs2_data = RV_if.reg_data;
            rom_in();
            trans.display("DRV");
            trans.next_rom_waddr = trans.next_rom_waddr + 1;
            drv2scb_mbox.put(trans);
            drv2mon_mbox.put(trans);
            #7;
        end
    endtask  //run

endclass  //driver

class monitor;

    virtual RV32I_interface RV_if;
    mailbox #(transaction) mon2scb_mbox;
    mailbox #(transaction) drv2mon_mbox;
    
    transaction trans;
    int bit_count;
    event mon_next_event;

    function new(mailbox#(transaction) mon2scb_mbox, mailbox #(transaction) drv2mon_mbox,
                 virtual RV32I_interface RV_if, event mon_next_event);
        this.mon2scb_mbox = mon2scb_mbox;
        this.drv2mon_mbox = drv2mon_mbox;
        this.RV_if = RV_if;
        this.mon_next_event = mon_next_event;

    endfunction

    task run();
        trans = new();
        forever begin
            #4;
            drv2mon_mbox.get(trans);
            #3;
            RV_if.reg_addr = trans.rd;
            #1;
            trans.rd_data = RV_if.reg_data;
            #1;
            trans.display("MON");
            mon2scb_mbox.put(trans);
            #1;
        end
    endtask  //run

endclass  //monitor

class scoreboard;

    mailbox #(transaction) mon2scb_mbox;
    mailbox #(transaction) drv2scb_mbox;

    transaction tr_mon;  //from monitor
    transaction tr_drv;  //from driver

    event gen_next_event;

    int pass_count = 0;
    int fail_count = 0;

    int add_pass_count = 0;
    int sub_pass_count = 0;
    int sll_pass_count = 0;
    int slt_pass_count = 0;
    int sltu_pass_count = 0;
    int xor_pass_count = 0;
    int srl_pass_count = 0;
    int sra_pass_count = 0;
    int or_pass_count = 0;
    int and_pass_count = 0;

    function new(mailbox#(transaction) mon2scb_mbox,
                 mailbox#(transaction) drv2scb_mbox, event gen_next_event);
        this.mon2scb_mbox   = mon2scb_mbox;
        this.drv2scb_mbox   = drv2scb_mbox;
        this.gen_next_event = gen_next_event;
    endfunction  //new()

    task run();
        forever begin
            #9;
            mon2scb_mbox.get(tr_mon);
            drv2scb_mbox.get(tr_drv);
            tr_drv.display("SCB from drv");
            case (tr_mon.funct)
                1, 5, 13: begin
                    $display("rs1 = %d, rs1_data = %32b", tr_mon.rs1, tr_mon.rs1_data);
                    $display("rs2 = %d, rs2_data = %d", tr_mon.rs2, tr_mon.rs2_data);
                    $display("funct = %4b", tr_mon.funct);
                end
                4, 6, 7: begin
                    $display("rs1 = %d, rs1_data = %32b", tr_mon.rs1, tr_mon.rs1_data);
                    $display("rs2 = %d, rs2_data = %32b", tr_mon.rs2, tr_mon.rs2_data);
                    $display("funct = %4b", tr_mon.funct);
                end
                0, 8, 2, 3 : begin
                    $display("rs1 = %d, rs1_data = %8x", tr_mon.rs1, tr_mon.rs1_data);
                    $display("rs2 = %d, rs2_data = %8x", tr_mon.rs2, tr_mon.rs2_data);
                    $display("funct = %4b", tr_mon.funct);
                end
            endcase
            

            case (tr_mon.funct)
                `ADD:begin
                    if (tr_mon.rd_data == tr_mon.rs1_data + tr_mon.rs2_data) begin
                        pass_count++;
                        add_pass_count++;
                        $display("ADD Pass : rd = %d, expected_rd_data = %8x, result_rd_data = %8x",
                                tr_mon.rd, tr_mon.rs1_data + tr_mon.rs2_data, tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("ADD Fail : rd = %d, expected_rd_data = %8x, result_rd_data = %8x",
                                tr_mon.rd, tr_mon.rs1_data + tr_mon.rs2_data, tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `SUB:begin
                    if (tr_mon.rd_data == tr_mon.rs1_data - tr_mon.rs2_data) begin
                        pass_count++;
                        sub_pass_count++;
                        $display("SUB Pass : rd = %d, expected_rd_data = %8x, result_rd_data = %8x",
                                tr_mon.rd, tr_mon.rs1_data - tr_mon.rs2_data, tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("SUB Fail : rd = %d, expected_rd_data = %8x, result_rd_data = %8x",
                                tr_mon.rd, tr_mon.rs1_data - tr_mon.rs2_data, tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `SLL:begin
                    if (tr_mon.rd_data == (tr_mon.rs1_data << tr_mon.rs2_data[4:0])) begin
                        pass_count++;
                        sll_pass_count++;
                        $display("SLL Pass : rd = %d, shift_amount : %d", tr_mon.rd, tr_mon.rs2_data[4:0]);
                        $display("expected_rd_data = %32b", (tr_mon.rs1_data << tr_mon.rs2_data[4:0]));
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("SLL Fail : rd = %d, shift_amount : %d", tr_mon.rd, tr_mon.rs2_data[4:0]);
                        $display("expected_rd_data = %32b", (tr_mon.rs1_data << tr_mon.rs2_data[4:0]));
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `SRL:begin
                    if (tr_mon.rd_data == (tr_mon.rs1_data >> tr_mon.rs2_data[4:0])) begin
                        pass_count++;
                        srl_pass_count++;
                        $display("SRL Pass : rd = %d, shift_amount : %d", tr_mon.rd, tr_mon.rs2_data[4:0]);
                        $display("expected_rd_data = %32b", (tr_mon.rs1_data >> tr_mon.rs2_data[4:0]));
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("SRL Fail : rd = %d, shift_amount : %d", tr_mon.rd, tr_mon.rs2_data[4:0]);
                        $display("expected_rd_data = %32b", (tr_mon.rs1_data >> tr_mon.rs2_data[4:0]));
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `SRA:begin
                    if (tr_mon.rd_data == ($signed(tr_mon.rs1_data) >> tr_mon.rs2_data[4:0])) begin
                        pass_count++;
                        sra_pass_count++;
                        $display("SRA Pass : rd = %d, shift_amount : %d", tr_mon.rd, tr_mon.rs2_data[4:0]);
                        $display("expected_rd_data = %32b", ($signed(tr_mon.rs1_data) >> tr_mon.rs2_data[4:0]));
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("SRA Fail : rd = %d, shift_amount : %d", tr_mon.rd, tr_mon.rs2_data[4:0]);
                        $display("expected_rd_data = %32b", ($signed(tr_mon.rs1_data) >> tr_mon.rs2_data[4:0]));
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `SLT:begin
                    if (tr_mon.rd_data == ($signed(tr_mon.rs1_data) < $signed(tr_mon.rs2_data))) begin
                        pass_count++;
                        slt_pass_count++;
                        $display("SLT Pass : rd = %d, expected_rd_data = %b, result_rd_data = %b",
                                tr_mon.rd, ($signed(tr_mon.rs1_data) < $signed(tr_mon.rs2_data)), tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("SLT Fail : rd = %d, expected_rd_data = %b, result_rd_data = %b",
                                tr_mon.rd, ($signed(tr_mon.rs1_data) < $signed(tr_mon.rs2_data)), tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `SLTU:begin
                    if (tr_mon.rd_data == (tr_mon.rs1_data < tr_mon.rs2_data)) begin
                        pass_count++;
                        sltu_pass_count++;
                        $display("SLTU Pass : rd = %d, expected_rd_data = %b, result_rd_data = %b",
                                tr_mon.rd, (tr_mon.rs1_data < tr_mon.rs2_data), tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("SLTU Fail : rd = %d, expected_rd_data = %b, result_rd_data = %b",
                                tr_mon.rd, (tr_mon.rs1_data < tr_mon.rs2_data), tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `XOR:begin
                    if (tr_mon.rd_data == (tr_mon.rs1_data ^ tr_mon.rs2_data)) begin
                        pass_count++;
                        xor_pass_count++;
                        $display("XOR Pass : rd = %d", tr_mon.rd);
                        $display("expected_rd_data = %32b", tr_mon.rs1_data ^ tr_mon.rs2_data);
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("XOR Fail : rd = %d", tr_mon.rd);
                        $display("expected_rd_data = %32b", tr_mon.rs1_data ^ tr_mon.rs2_data);
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `OR:begin
                    if (tr_mon.rd_data == (tr_mon.rs1_data | tr_mon.rs2_data)) begin
                        pass_count++;
                        or_pass_count++;
                        $display("OR Pass : rd = %d", tr_mon.rd);
                        $display("expected_rd_data = %32b", tr_mon.rs1_data | tr_mon.rs2_data);
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("OR Fail : rd = %d", tr_mon.rd);
                        $display("expected_rd_data = %32b", tr_mon.rs1_data | tr_mon.rs2_data);
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                    end
                end
                `AND:begin
                    if (tr_mon.rd_data == (tr_mon.rs1_data & tr_mon.rs2_data)) begin
                        pass_count++;
                        and_pass_count++;
                        $display("AND Pass : rd = %d", tr_mon.rd);
                        $display("expected_rd_data = %32b", tr_mon.rs1_data & tr_mon.rs2_data);
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                        
                    end else begin
                        fail_count++;
                        $display("AND Fail : rd = %d", tr_mon.rd);
                        $display("expected_rd_data = %32b", tr_mon.rs1_data & tr_mon.rs2_data);
                        $display("result_rd_data = %32b", tr_mon.rd_data);
                        $display(" ");
                    end
                end
            endcase


            ->gen_next_event;
        end
    endtask  //run

endclass  //scoreboard

class environment;

    transaction            trans;
    mailbox #(transaction) gen2drv_mbox;
    mailbox #(transaction) mon2scb_mbox;
    mailbox #(transaction) drv2mon_mbox;
    mailbox #(transaction) drv2scb_mbox;
    event                  gen_next_event;
    event                  mon_next_event;
    generator              gen;
    driver                 drv;
    monitor                mon;
    scoreboard             scb;

    function new(virtual RV32I_interface RV_if);
        gen2drv_mbox = new();
        mon2scb_mbox = new();
        drv2mon_mbox = new();
        drv2scb_mbox = new();
        gen = new(gen2drv_mbox, gen_next_event);
        drv = new(gen2drv_mbox, drv2scb_mbox, drv2mon_mbox, RV_if, mon_next_event);
        mon = new(mon2scb_mbox, drv2mon_mbox, RV_if, mon_next_event);
        scb = new(mon2scb_mbox, drv2scb_mbox, gen_next_event);
    endfunction  //new()
    task reset();
        drv.reset();
        #1;
    endtask  //reset

    task report();
        $display("========================================================");
        $display("===================== Test Report ======================");
        $display("========================================================");
        $display("==                  Total Test : %3d                  ==",
                 gen.total_count);
        $display("==                  Pass Test  : %3d                  ==",
                 scb.pass_count);
        $display("==                  Fail Test  : %3d                  ==",
                 scb.fail_count);
        $display("");
        $display("==                  add_pass  : %3d                  ==", scb.add_pass_count);
        $display("==                  sub_pass  : %3d                  ==", scb.sub_pass_count);
        $display("==                  sll_pass  : %3d                  ==", scb.sll_pass_count);
        $display("==                  slt_pass  : %3d                  ==", scb.slt_pass_count);
        $display("==                  sltu_pass  : %3d                  ==", scb.sltu_pass_count);
        $display("==                  xor_pass  : %3d                  ==", scb.xor_pass_count);
        $display("==                  srl_pass  : %3d                  ==", scb.srl_pass_count);
        $display("==                  sra_pass  : %3d                  ==", scb.sra_pass_count);
        $display("==                  or_pass  : %3d                  ==", scb.or_pass_count);
        $display("==                  and_pass  : %3d                  ==", scb.and_pass_count);

        
        $display("========================================================");
        $display("================= Test bench is finish =================");
        $display("========================================================");
    endtask  //report

    task run();
        fork
            gen.run(1000);
            drv.run();
            mon.run();
            scb.run();
        join_any
        #10;
        report();
    endtask  //run

endclass  //environment


module tb_RV32I_verif ();

    RV32I_interface RV_if_tb ();
    environment env;

    RV32I_TOP DUT(
        .clk(RV_if_tb.clk),
        .rst(RV_if_tb.rst),
        .rom_wdata(RV_if_tb.rom_wdata),
        .rom_waddr(RV_if_tb.rom_waddr),
        .reg_addr(RV_if_tb.reg_addr),
        .reg_data(RV_if_tb.reg_data)
    );

    

    always #5 RV_if_tb.clk = ~RV_if_tb.clk;

    initial begin
        env = new(RV_if_tb);
        env.reset();
        env.run();
        #100;
        $stop;
    end

endmodule