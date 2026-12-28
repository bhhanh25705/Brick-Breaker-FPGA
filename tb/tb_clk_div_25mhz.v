`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 05:00:07 PM
// Design Name: 
// Module Name: tb_clk_div_25mhz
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

module tb_clk_div_25mhz;
    reg clk_100mhz = 0;
    wire clk_25mhz;
    always #5 clk_100mhz = ~clk_100mhz;
    clk_div_25mhz dut (
        .clk_100mhz(clk_100mhz), .clk_25mhz(clk_25mhz)
    );

    integer errors = 0;
    integer i;
    time t_rise, t_fall;
    integer checks_ok = 0;

    task check;
        input ok;
        input [8*90-1:0] msg;
        begin
            if (ok === 1'b1) begin
                checks_ok = checks_ok + 1;
                $display("PASS: %0s", msg);
            end else begin
                errors = errors + 1;
                $display("FAIL: %0s", msg);
            end
        end
    endtask

    initial begin
        #1;
        check(dut.div_cnt == 0 && clk_25mhz == 0,
              "Initial counter and clock");
        @(posedge clk_25mhz);
        for (i=0; i<8; i=i+1) begin
            t_rise = $time;
            @(negedge clk_25mhz);
            t_fall = $time;
            check(t_fall-t_rise == 20, "High time = 20 ns");
            @(posedge clk_25mhz);
            check($time-t_fall == 20, "Low time = 20 ns");
            check($time-t_rise == 40, "Period = 40 ns");
        end
        $display("CLOCK DIVIDER: %0d passed, %0d errors", checks_ok, errors);
        if (errors==0) $display("ALL CLOCK DIVIDER TESTS PASSED");
        else $display("CLOCK DIVIDER TEST FAILED");
        $finish;
    end
    initial begin #10000; $display("FAIL: timeout"); $finish; end
endmodule
