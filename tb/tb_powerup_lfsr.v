`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 05:20:03 PM
// Design Name: 
// Module Name: tb_powerup_lfsr
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module tb_powerup_lfsr;
    reg clk=0, reset=0, vsync=1, broken=0;
    reg [2:0] game_state=1;
    reg [9:0] spawn_x=280, spawn_y=376;

    wire pu_active, extra, expand, bonus;
    wire [9:0] pu_x, pu_y;
    wire [1:0] pu_type;
    always #20 clk=~clk;

    powerup_lfsr dut (
        .clk_100mhz(clk), .reset(reset), .vsync(vsync),
        .game_state(game_state), .brick_broken_pulse(broken),
        .spawn_x(spawn_x), .spawn_y(spawn_y),
        .paddle_x(10'd280), .paddle_w(8'd80),
        .pu_active(pu_active), .pu_x(pu_x), .pu_y(pu_y),
        .pu_type(pu_type), .effect_extra_life(extra),
        .effect_expand_paddle(expand), .effect_bonus_score(bonus)
    );

    integer errors=0, i;
    reg [15:0] expected_lfsr;
    wire [2:0] effects={extra,expand,bonus};

    task check;
        input ok;
        input [8*90-1:0] msg;
        begin
            if(ok === 1'b1) $display("PASS: %0s",msg);
            else begin errors=errors+1; $display("FAIL: %0s",msg); end
        end
    endtask

    function [1:0] item_type;
        input [15:0] s;
        begin
            case(s[5:4])
                2'b00: item_type=1;
                2'b01: item_type=2;
                default: item_type=3;
            endcase
        end
    endfunction

    // Cho den khi LFSR du dieu kien sinh loai vat pham can kiem tra
    task spawn;
        input [1:0] item;
        input [9:0] sx, sy;
        integer n;
        begin
            @(negedge clk);
            n=0;
            while((dut.lfsr[3:0]>=6 || item_type(dut.lfsr)!=item)
                    && n<10000) begin
                @(negedge clk);
                n=n+1;
            end
            check(n<10000,"LFSR finds requested item type");
            spawn_x=sx; spawn_y=sy; broken=1;
            @(negedge clk); broken=0;
            check(pu_active && pu_type==item && pu_x==sx+16 && pu_y==sy,
                  "Item spawned with correct type and position");
        end
    endtask

    // Lay mau o chu ky ngay sau canh cap nhat khung hinh
    task frame;
        begin
            repeat(4) @(negedge clk);
            vsync=0;
            repeat(3) @(negedge clk);
            vsync=1;
        end
    endtask

    task collect;
        input [1:0] item;
        input [2:0] expected_effect;
        begin
            spawn(item,10'd280,10'd376);
            frame;
            check(!pu_active && effects==expected_effect,
                  "Collected item and correct one-hot effect");
            @(negedge clk);
            check(effects==0,"Effect clears after one clock");
        end
    endtask

    initial begin
        #1 reset=1;
        repeat(3) @(negedge clk);
        check(dut.lfsr==16'hACE1 && !pu_active && effects==0,
              "Reset seed ACE1 and inactive item");
        expected_lfsr=16'hACE1;
        reset=0;
        for(i=0;i<32;i=i+1) begin
            expected_lfsr={expected_lfsr[14:0],
                           expected_lfsr[15]^expected_lfsr[13]^
                           expected_lfsr[12]^expected_lfsr[10]};
            @(negedge clk);
            if(dut.lfsr!==expected_lfsr) begin
                errors=errors+1; $display("FAIL: LFSR step %0d",i);
            end
        end
        check(dut.lfsr==expected_lfsr,"LFSR shift and XOR feedback");

        collect(2'd1,3'b100);
        collect(2'd2,3'b010);
        collect(2'd3,3'b001);

        spawn(2'd1,10'd280,10'd120);
        frame;
        check(pu_active && pu_y==122,"Item falls 2 pixels per frame");
        game_state=2; frame;
        check(pu_active && pu_y==122,"Pause freezes item");
        game_state=5; frame;
        check(pu_active && pu_y==122,"Shop freezes item");
        game_state=0;
        @(negedge clk);
        check(!pu_active,"IDLE removes active item");
        game_state=1;

        spawn(2'd2,10'd130,10'd404);
        frame;
        check(!pu_active && effects==0,"Lava removes missed item");
        $display("POWER-UP errors: %0d",errors);
        if(errors==0) $display("ALL POWER-UP LFSR TESTS PASSED");
        else $display("POWER-UP LFSR TEST FAILED");
        $finish;
    end
    initial begin #10000000; $display("FAIL: timeout"); $finish; end
endmodule

