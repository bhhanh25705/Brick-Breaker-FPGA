`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/05/2026 03:03:05 PM
// Design Name: 
// Module Name: vga_controller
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

module vga_controller (
    input wire clk_25mhz,
    input wire reset,
    output reg hsync,
    output reg vsync,
    output reg video_on,
    output reg [9:0] x,
    output reg [9:0] y
);

    localparam H_DISPLAY = 640;
    localparam H_FRONT   = 16;
    localparam H_SYNC    = 96;
    localparam H_BACK    = 48;
    localparam H_MAX     = 799;

    localparam V_DISPLAY = 480;
    localparam V_FRONT   = 10;
    localparam V_SYNC    = 2;
    localparam V_BACK    = 33;
    localparam V_MAX     = 524;

    reg [9:0] h_count;
    reg [9:0] v_count;

    always @(posedge clk_25mhz or posedge reset) begin
        if (reset) begin
            h_count <= 10'd0;
            v_count <= 10'd0;
        end else begin
            if (h_count == H_MAX) begin
                h_count <= 10'd0;

                if (v_count == V_MAX)
                    v_count <= 10'd0;
                else
                    v_count <= v_count + 1'b1;
            end else begin
                h_count <= h_count + 1'b1;
            end
        end
    end

    always @(posedge clk_25mhz or posedge reset) begin
        if (reset) begin
            hsync <= 1'b1;
            vsync <= 1'b1;
            video_on <= 1'b0;
            x <= 10'd0;
            y <= 10'd0;
        end else begin
            hsync <= ~((h_count >= H_DISPLAY + H_FRONT) &&
                       (h_count < H_DISPLAY + H_FRONT + H_SYNC));
            vsync <= ~((v_count >= V_DISPLAY + V_FRONT) &&
                       (v_count < V_DISPLAY + V_FRONT + V_SYNC));
            video_on <= (h_count < H_DISPLAY) && (v_count < V_DISPLAY);
            x <= h_count;
            y <= v_count;
        end
    end
endmodule
