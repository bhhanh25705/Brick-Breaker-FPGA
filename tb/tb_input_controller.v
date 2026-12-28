`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 05:18:47 PM
// Design Name: 
// Module Name: tb_input_controller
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

module tb_input_controller;
    reg clk=0, reset=0;
    reg btn_right_raw=0, btn_left_raw=0, btn_pause_raw=0;
    wire move_right, move_left, pause_pulse;
    always #20 clk=~clk;

    input_controller dut (
        .clk_100mhz(clk), .reset(reset),
        .btn_right_raw(btn_right_raw),
        .btn_left_raw(btn_left_raw),
        .btn_pause_raw(btn_pause_raw),
        .move_right(move_right), .move_left(move_left),
        .pause_pulse(pause_pulse)
    );

    integer errors=0, pulse_count=0;
    reg pulse_prev=0;
    // Doc tin hieu sau khi cac lenh gan khong chan duoc cap nhat
    always @(posedge clk) begin
        #1;
        if(reset) begin pulse_count=0; pulse_prev=0; end
        else begin
            if(pause_pulse) pulse_count=pulse_count+1;
            if(pause_pulse && pulse_prev) begin
                errors=errors+1;
                $display("FAIL: pause pulse wider than one clock");
            end
            pulse_prev=pause_pulse;
        end
    end

    task check;
        input ok;
        input [8*90-1:0] msg;
        begin
            if(ok === 1'b1) $display("PASS: %0s",msg);
            else begin errors=errors+1; $display("FAIL: %0s",msg); end
        end
    endtask

    initial begin
        #1 reset=1;
        repeat(4) @(negedge clk);
        check(!move_right && !move_left && !pause_pulse,"Reset outputs");
        reset=0;

        // Tao xung nhieu 2 ms, ngan hon thoi gian chong doi 10 ms
        btn_right_raw=1; btn_pause_raw=1;
        #2000000;
        check(!move_right && pulse_count==0,"Reject 2 ms pulse");
        btn_right_raw=0; btn_pause_raw=0;
        #1000000;

        // Giu nut phai va nut tam dung, cho dong bo qua 2 chu ky va bat suon
        btn_right_raw=1; btn_pause_raw=1;
        #9900000;
        check(!move_right && pulse_count==0,"Not accepted before 10 ms");
        #200000;
        check(move_right && pulse_count==1,"Right and pause accepted after 10 ms");
        #1000000;
        check(move_right && !pause_pulse && pulse_count==1,
              "Holding BTN2 does not generate a second pulse");

        // Nha nut, tin hieu nha nut cung can chong doi
        btn_right_raw=0; btn_pause_raw=0;
        #9900000;
        check(move_right,"Release not accepted too early");
        #200000;
        check(!move_right && !dut.pause_clean,"Debounced release");

        // Nhan nut trai va nut tam dung lan thu hai
        btn_left_raw=1; btn_pause_raw=1;
        #10100000;
        check(move_left && !move_right,"Left button accepted");
        check(pulse_count==2,"Second BTN2 press generates one pulse");
        btn_left_raw=0; btn_pause_raw=0;
        #10100000;
        check(!move_left && !pause_pulse && pulse_count==2,"Final release");

        $display("INPUT errors: %0d, BTN2 pulses: %0d",errors,pulse_count);
        if(errors==0) $display("ALL INPUT CONTROLLER TESTS PASSED");
        else $display("INPUT CONTROLLER TEST FAILED");
        $finish;
    end
    initial begin #60000000; $display("FAIL: timeout"); $finish; end
endmodule

