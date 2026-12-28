`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 05:37:14 PM
// Design Name: 
// Module Name: tb_vga_controller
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

module tb_vga_controller;
    reg clk = 0, reset = 0;
    always #20 clk = ~clk;
    wire hsync, vsync, video_on;
    wire [9:0] x, y;

    vga_controller dut (
        .clk_25mhz(clk), .reset(reset),
        .hsync(hsync), .vsync(vsync), .video_on(video_on),
        .x(x), .y(y)
    );

    integer errors = 0;
    integer i, ex, ey;
    integer visible = 0, hlow = 0, vlow = 0;
    integer pixel_errors = 0;
    reg expected_h, expected_v, expected_on;

    task check;
        input ok;
        input [8*90-1:0] msg;
        begin
            if (ok === 1'b1) $display("PASS: %0s", msg);
            else begin errors=errors+1; $display("FAIL: %0s", msg); end
        end
    endtask

    initial begin
        #1 reset=1;
        repeat(3) @(negedge clk);
        check(x==0 && y==0 && hsync && vsync && !video_on,
              "Reset output values");
        reset=0;

        // Kiem tra tung diem anh trong mot khung hinh 800 x 525
        for(i=0; i<420000; i=i+1) begin
            @(posedge clk); #1;
            ex=i%800;
            ey=i/800;
            expected_h=!(ex>=656 && ex<752);
            expected_v=!(ey>=490 && ey<492);
            expected_on=(ex<640 && ey<480);
            if(x !== ex[9:0] || y !== ey[9:0] ||
               hsync !== expected_h || vsync !== expected_v ||
               video_on !== expected_on) begin
                pixel_errors=pixel_errors+1;
                if(pixel_errors<=8)
                    $display("FAIL pixel %0d: x=%0d y=%0d h=%b v=%b on=%b",
                             i,x,y,hsync,vsync,video_on);
            end
            if(video_on) visible=visible+1;
            if(!hsync) hlow=hlow+1;
            if(!vsync) vlow=vlow+1;
        end
        check(pixel_errors==0, "All pixel coordinates and sync signals");
        check(visible==307200, "Visible pixel count");
        check(hlow==50400, "HSYNC low count");
        check(vlow==1600, "VSYNC low count");
        @(posedge clk); #1;
        check(x==0 && y==0 && video_on, "Frame wraps to pixel (0,0)");
        $display("Total pixels   : %0d",i);
        $display("Visible pixels : %0d",visible);
        $display("HSYNC low      : %0d",hlow);
        $display("VSYNC low      : %0d",vlow);
        $display("VGA errors     : %0d, pixel mismatches: %0d",errors,pixel_errors);
        if(errors==0) $display("ALL VGA CONTROLLER TESTS PASSED");
        else $display("VGA CONTROLLER TEST FAILED");
        $finish;
    end
    initial begin #20000000; $display("FAIL: timeout"); $finish; end
endmodule

