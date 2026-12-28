`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/16/2026 10:31:32 AM
// Design Name: 
// Module Name: input_controller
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

module input_controller (
    input wire clk_100mhz,
    input wire reset,
    input wire btn_right_raw,
    input wire btn_left_raw,
    input wire btn_pause_raw,

    output wire move_right,
    output wire move_left,
    output reg  pause_pulse
);

    localparam DEBOUNCE_MAX = 20'd250_000;

    wire right_clean;
    wire left_clean;
    wire pause_clean;
    reg  pause_prev;

    debouncer #(.MAX_COUNT(DEBOUNCE_MAX)) db_right (
        .clk(clk_100mhz),
        .reset(reset),
        .btn_in(btn_right_raw),
        .btn_out(right_clean)
    );

    debouncer #(.MAX_COUNT(DEBOUNCE_MAX)) db_left (
        .clk(clk_100mhz),
        .reset(reset),
        .btn_in(btn_left_raw),
        .btn_out(left_clean)
    );

    debouncer #(.MAX_COUNT(DEBOUNCE_MAX)) db_pause (
        .clk(clk_100mhz),
        .reset(reset),
        .btn_in(btn_pause_raw),
        .btn_out(pause_clean)
    );

    assign move_right = right_clean;
    assign move_left  = left_clean;

    always @(posedge clk_100mhz or posedge reset) begin
        if (reset) begin
            pause_prev  <= 1'b0;
            pause_pulse <= 1'b0;
        end else begin
            pause_prev  <= pause_clean;
            pause_pulse <= pause_clean & ~pause_prev;
        end
    end

endmodule

module debouncer #(
    parameter MAX_COUNT = 20'd250_000
)(
    input wire clk,
    input wire reset,
    input wire btn_in,
    output reg btn_out
);

    reg [19:0] count;

    (* ASYNC_REG = "TRUE" *)
    reg btn_sync_0, btn_sync_1;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            btn_sync_0 <= 1'b0;
            btn_sync_1 <= 1'b0;
        end else begin
            btn_sync_0 <= btn_in;
            btn_sync_1 <= btn_sync_0;
        end
    end

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            count   <= 20'd0;
            btn_out <= 1'b0;
        end else if (btn_sync_1 == btn_out) begin
            count <= 20'd0;
        end else begin
            if (count == MAX_COUNT - 1'b1) begin
                btn_out <= btn_sync_1;
                count   <= 20'd0;
            end else begin
                count <= count + 1'b1;
            end
        end
    end

endmodule
