`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/17/2026 02:13:16 PM
// Design Name: 
// Module Name: powerup_lfsr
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

module powerup_lfsr (
    input wire clk_100mhz,
    input wire reset,
    input wire vsync,
    input wire [2:0] game_state,
    input wire brick_broken_pulse,
    input wire [9:0] spawn_x,
    input wire [9:0] spawn_y,
    input wire [9:0] paddle_x,
    input wire [7:0] paddle_w,

    output reg        pu_active,
    output reg [9:0]  pu_x,
    output reg [9:0]  pu_y,
    output reg [1:0]  pu_type,

    output reg effect_extra_life,
    output reg effect_expand_paddle,
    output reg effect_bonus_score
);

    localparam [2:0] STATE_PAUSE  = 3'd2;
    localparam [2:0] STATE_SHOP   = 3'd5;
    localparam [2:0] STATE_PLAY   = 3'd1;
    localparam [9:0] PADDLE_Y_TOP = 10'd388;
    localparam [9:0] PADDLE_H     = 10'd12;
    localparam [9:0] LAVA_Y_TOP   = 10'd416;
    localparam [9:0] PU_SIZE      = 10'd12;
    localparam [9:0] PU_SPEED     = 10'd2;

    reg [15:0] lfsr;
    wire lfsr_feedback = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

    always @(posedge clk_100mhz or posedge reset) begin
        if (reset)
            lfsr <= 16'hACE1;
        else
            lfsr <= {lfsr[14:0], lfsr_feedback};
    end

    (* ASYNC_REG = "TRUE" *) reg vsync_d0, vsync_d1, vsync_d2;
    always @(posedge clk_100mhz or posedge reset) begin
        if (reset) begin
            vsync_d0 <= 1'b1;
            vsync_d1 <= 1'b1;
            vsync_d2 <= 1'b1;
        end else begin
            vsync_d0 <= vsync;
            vsync_d1 <= vsync_d0;
            vsync_d2 <= vsync_d1;
        end
    end
    wire frame_tick = vsync_d2 && !vsync_d1;

    always @(posedge clk_100mhz or posedge reset) begin
        if (reset) begin
            pu_active            <= 1'b0;
            pu_x                 <= 10'd0;
            pu_y                 <= 10'd0;
            pu_type              <= 2'b00;
            effect_extra_life    <= 1'b0;
            effect_expand_paddle <= 1'b0;
            effect_bonus_score   <= 1'b0;
        end else begin
            effect_extra_life    <= 1'b0;
            effect_expand_paddle <= 1'b0;
            effect_bonus_score   <= 1'b0;

            if (game_state != STATE_PLAY && game_state != STATE_PAUSE && game_state != STATE_SHOP) begin
                pu_active <= 1'b0;
            end else if (game_state == STATE_PLAY) begin
                if (brick_broken_pulse && !pu_active) begin
                    if (lfsr[3:0] < 4'd6) begin
                        pu_active <= 1'b1;
                        pu_x      <= spawn_x + 10'd16;
                        pu_y      <= spawn_y;
                        case (lfsr[5:4])
                            2'b00:   pu_type <= 2'b01;
                            2'b01:   pu_type <= 2'b10;
                            default: pu_type <= 2'b11;
                        endcase
                    end
                end else if (pu_active && frame_tick) begin
                    if ((pu_x + PU_SIZE >= paddle_x) &&
                        (pu_x <= paddle_x + paddle_w) &&
                        (pu_y + PU_SIZE >= PADDLE_Y_TOP) &&
                        (pu_y <= PADDLE_Y_TOP + PADDLE_H)) begin
                        pu_active <= 1'b0;
                        case (pu_type)
                            2'b01: effect_extra_life    <= 1'b1;
                            2'b10: effect_expand_paddle <= 1'b1;
                            2'b11: effect_bonus_score   <= 1'b1;
                        endcase
                    end else if (pu_y + PU_SIZE >= LAVA_Y_TOP) begin
                        pu_active <= 1'b0;
                    end else begin
                        pu_y <= pu_y + PU_SPEED;
                    end
                end
            end
        end
    end

endmodule
