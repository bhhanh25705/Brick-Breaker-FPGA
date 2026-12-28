`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/05/2026 03:42:31 PM
// Design Name: 
// Module Name: brick_breaker_top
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

module brick_breaker_top (
    input wire clk_100mhz,
    input wire reset,
    input wire btn_right,
    input wire btn_left,
    input wire btn_pause,

    output wire [2:0] led,

    output wire VGA_HS,
    output wire VGA_VS,
    output wire [3:0] VGA_R,
    output wire [3:0] VGA_G,
    output wire [3:0] VGA_B
);

    // 1. CLOCK DIVIDER: 100 MHz -> 25 MHz

    wire clk_25mhz;
    wire sys_reset;

    (* KEEP_HIERARCHY = "yes" *)
    clk_div_25mhz u_clk_div (
        .clk_100mhz(clk_100mhz),
        .clk_25mhz(clk_25mhz)
    );

    assign sys_reset = reset;

    // 2. RESET SYNCHRONIZER

    (* ASYNC_REG = "TRUE" *)
    reg [1:0] rst25_pipe = 2'b11;

    always @(posedge clk_25mhz or posedge sys_reset) begin
        if (sys_reset)
            rst25_pipe <= 2'b11;
        else
            rst25_pipe <= {rst25_pipe[0], 1'b0};
    end

    wire reset_25 = rst25_pipe[1];

    // 3. VGA CONTROLLER

    wire video_on;
    wire [9:0] x, y;

    vga_controller vga_inst (
        .clk_25mhz(clk_25mhz),
        .reset(reset_25),
        .hsync(VGA_HS),
        .vsync(VGA_VS),
        .video_on(video_on),
        .x(x),
        .y(y)
    );

    // 4. INPUT CONTROLLER - 25 MHz

    wire move_right;
    wire move_left;
    wire pause_pulse;

    input_controller input_inst (
        .clk_100mhz(clk_25mhz),
        .reset(reset_25),

        .btn_right_raw(btn_right),
        .btn_left_raw(btn_left),
        .btn_pause_raw(btn_pause),

        .move_right(move_right),
        .move_left(move_left),
        .pause_pulse(pause_pulse)
    );

    // 5. GAME SIGNALS

    wire [9:0] paddle_x;
    wire [9:0] ball_x, ball_y;

    wire [7:0] paddle_w;
    wire [47:0] brick_grid;

    wire [2:0] lives;
    wire [3:0] level;

    wire [15:0] score_bcd;
    wire [15:0] high_score_bcd;
    wire [15:0] coin_bcd;

    wire [2:0] game_state;

    wire [1:0] shop_cursor;
    wire shop_preview;
    wire [1:0] shop_preview_idx;
    wire shop_preview_owned;
    wire [15:0] shop_price_bcd;
    wire [1:0] ball_color_sel;
    wire [1:0] bg_color_sel;
    wire [1:0] paddle_color_sel;

    // 6. LED STATUS

    assign led[0] = move_right;
    assign led[1] = move_left;
    assign led[2] = (game_state == 3'd2);

    // 7. POWER-UP SIGNALS

    wire brick_broken_pulse;
    wire [9:0] spawn_x, spawn_y;

    wire pu_active;
    wire [9:0] pu_x, pu_y;
    wire [1:0] pu_type;

    wire effect_extra_life;
    wire effect_expand_paddle;
    wire effect_bonus_score;

    // 8. GAME LOGIC - 25 MHz

    game_logic logic_inst (
        .clk_100mhz(clk_25mhz),
        .reset(reset_25),
        .vsync(VGA_VS),

        .move_right(move_right),
        .move_left(move_left),
        .pause_pulse(pause_pulse),

        .effect_extra_life(effect_extra_life),
        .effect_expand_paddle(effect_expand_paddle),
        .effect_bonus_score(effect_bonus_score),

        .brick_broken_pulse(brick_broken_pulse),
        .spawn_x(spawn_x),
        .spawn_y(spawn_y),

        .paddle_x(paddle_x),
        .paddle_w(paddle_w),
        .ball_x(ball_x),
        .ball_y(ball_y),
        .brick_grid(brick_grid),

        .lives(lives),
        .level(level),

        .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd),
        .coin_bcd(coin_bcd),

        .game_state(game_state),
        .shop_cursor(shop_cursor),
        .shop_preview(shop_preview),
        .shop_preview_idx(shop_preview_idx),
        .shop_preview_owned(shop_preview_owned),
        .shop_price_bcd(shop_price_bcd),

        .ball_color_sel(ball_color_sel),
        .bg_color_sel(bg_color_sel),
        .paddle_color_sel(paddle_color_sel)
    );

    // 9. POWER-UP LFSR - 25 MHz

    powerup_lfsr powerup_inst (
        .clk_100mhz(clk_25mhz),
        .reset(reset_25),
        .vsync(VGA_VS),

        .game_state(game_state),
        .brick_broken_pulse(brick_broken_pulse),

        .spawn_x(spawn_x),
        .spawn_y(spawn_y),

        .paddle_x(paddle_x),
        .paddle_w(paddle_w),

        .pu_active(pu_active),
        .pu_x(pu_x),
        .pu_y(pu_y),
        .pu_type(pu_type),

        .effect_extra_life(effect_extra_life),
        .effect_expand_paddle(effect_expand_paddle),
        .effect_bonus_score(effect_bonus_score)
    );

    // 10. VIDEO RENDERER

    video_renderer renderer_inst (
        .video_on(video_on),
        .x(x),
        .y(y),

        .paddle_x(paddle_x),
        .paddle_w(paddle_w),

        .ball_x(ball_x),
        .ball_y(ball_y),
        .brick_grid(brick_grid),

        .lives(lives),
        .level(level),

        .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd),
        .coin_bcd(coin_bcd),

        .game_state(game_state),
        .shop_cursor(shop_cursor),
        .shop_preview(shop_preview),
        .shop_preview_idx(shop_preview_idx),
        .shop_preview_owned(shop_preview_owned),
        .shop_price_bcd(shop_price_bcd),

        .ball_color_sel(ball_color_sel),
        .bg_color_sel(bg_color_sel),
        .paddle_color_sel(paddle_color_sel),

        .pu_active(pu_active),
        .pu_x(pu_x),
        .pu_y(pu_y),
        .pu_type(pu_type),

        .VGA_R(VGA_R),
        .VGA_G(VGA_G),
        .VGA_B(VGA_B)
    );

endmodule