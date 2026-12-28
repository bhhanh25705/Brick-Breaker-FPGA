`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/17/2026 02:10:35 PM
// Design Name: 
// Module Name: game_logic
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

module game_logic (
    input wire clk_100mhz,
    input wire reset,
    input wire vsync,
    input wire move_right,
    input wire move_left,
    input wire pause_pulse,

    input wire effect_extra_life,
    input wire effect_expand_paddle,
    input wire effect_bonus_score,

    output reg       brick_broken_pulse,
    output reg [9:0] spawn_x,
    output reg [9:0] spawn_y,

    output reg [9:0]  paddle_x,
    output reg [7:0]  paddle_w,
    output reg [9:0]  ball_x,
    output reg [9:0]  ball_y,
    output reg [47:0] brick_grid,       // 3 hang x 8 cot = 24 gach (48 bit)
    output reg [2:0]  lives,
    output reg [3:0]  level,
    output reg [15:0] score_bcd,
    output reg [15:0] high_score_bcd,
    output reg [15:0] coin_bcd,
    output reg [2:0]  game_state,

    // Thong so Shop
    output reg        shop_preview,
    output reg [1:0]  shop_preview_idx,
    output wire       shop_preview_owned,
    output wire [15:0] shop_price_bcd,
    output reg [1:0]  shop_cursor,      // 0: BALL, 1: BG, 2: PAD, 3: EXIT
    output reg [1:0]  ball_color_sel,
    output reg [1:0]  bg_color_sel,
    output reg [1:0]  paddle_color_sel
);

    localparam [2:0] STATE_IDLE      = 3'd0;
    localparam [2:0] STATE_PLAY      = 3'd1;
    localparam [2:0] STATE_PAUSE     = 3'd2;
    localparam [2:0] STATE_GAME_OVER = 3'd3;
    localparam [2:0] STATE_WIN       = 3'd4;
    localparam [2:0] STATE_SHOP      = 3'd5;
    localparam [2:0] STATE_LEVEL_COMPLETE = 3'd6;

    localparam [15:0] BALL_PRICE_BCD = 16'h0030;
    localparam [15:0] BG_PRICE_BCD   = 16'h0050;
    localparam [15:0] PAD_PRICE_BCD  = 16'h0070;

    assign shop_price_bcd = (shop_cursor == 2'd0) ? BALL_PRICE_BCD :
                            (shop_cursor == 2'd1) ? BG_PRICE_BCD :
                            (shop_cursor == 2'd2) ? PAD_PRICE_BCD : 16'h0000;

    // Toa do san choi thu gon (408 x 344 px)
    localparam [9:0] WALL_LEFT    = 10'd116;
    localparam [9:0] WALL_RIGHT   = 10'd524;
    localparam [9:0] WALL_TOP     = 10'd72;
    localparam [9:0] LAVA_Y_TOP   = 10'd416;

    localparam [9:0] PADDLE_Y_TOP = 10'd388;
    localparam [7:0] PADDLE_W_DEF = 8'd80;
    localparam [7:0] PADDLE_W_EXP = 8'd120;
    localparam [9:0] PADDLE_SPEED = 10'd6;
    localparam [9:0] BALL_SIZE    = 10'd8;

    (* ASYNC_REG = "TRUE" *) reg vsync_d0, vsync_d1, vsync_d2;
    reg mr_d, ml_d, combo_d;

    always @(posedge clk_100mhz or posedge reset) begin
        if (reset) begin
            vsync_d0 <= 1'b1;
            vsync_d1 <= 1'b1;
            vsync_d2 <= 1'b1;
            mr_d     <= 1'b0;
            ml_d     <= 1'b0;
            combo_d  <= 1'b0;
        end else begin
            vsync_d0 <= vsync;
            vsync_d1 <= vsync_d0;
            vsync_d2 <= vsync_d1;
            mr_d     <= move_right;
            ml_d     <= move_left;
            combo_d  <= (move_right && move_left);
        end
    end

    wire frame_tick       = vsync_d2 && !vsync_d1;
    wire right_pulse      = move_right && !mr_d;
    wire left_pulse       = move_left && !ml_d;
    wire shop_combo_pulse = (move_right && move_left) && !combo_d;

    function [47:0] get_level_bricks;
        input [3:0] lvl;
        begin
            case (lvl)
                4'd1: get_level_bricks = {
                    {8{2'b00}}, 
                    {8{2'b00}}, 
                    {2'b00, {6{2'b01}}, 2'b00} 
                };
                4'd2: get_level_bricks = {
                    {8{2'b00}}, 
                    {2'b00, {6{2'b01}}, 2'b00}, 
                    {2'b11, {6{2'b01}}, 2'b11}  
                };
                default: get_level_bricks = {
                    {2'b00, {6{2'b01}}, 2'b00}, 
                    {2'b00, {2{2'b10}}, {2{2'b01}}, {2{2'b10}}, 2'b00}, 
                    {2'b11, {6{2'b01}}, 2'b11}  
                };
            endcase
        end
    endfunction

    function [15:0] add_score_tens;
        input [15:0] cur_bcd;
        input [3:0] tens;
        reg [4:0] t, h, k;
        begin
            t = {1'b0, cur_bcd[7:4]} + {1'b0, tens};
            h = {1'b0, cur_bcd[11:8]};
            k = {1'b0, cur_bcd[15:12]};
            if (t >= 5'd20) begin
                t = t - 5'd20;
                h = h + 5'd2;
            end else if (t >= 5'd10) begin
                t = t - 5'd10;
                h = h + 5'd1;
            end
            if (h >= 5'd10) begin
                h = h - 5'd10;
                k = k + 5'd1;
            end
            if (k >= 5'd10)
                add_score_tens = 16'h9990;
            else
                add_score_tens = {k[3:0], h[3:0], t[3:0], cur_bcd[3:0]};
        end
    endfunction

    function [15:0] sub_coin_bcd;
        input [15:0] cur_bcd;
        input [15:0] price_bcd;
        reg borrow;
        reg [4:0] digit_a, digit_b;
        integer n;
        begin
            sub_coin_bcd = cur_bcd;
            borrow = 1'b0;
            if (cur_bcd >= price_bcd) begin
                for (n=0; n<4; n=n+1) begin
                    digit_a = {1'b0,cur_bcd[n*4 +: 4]};
                    digit_b = {1'b0,price_bcd[n*4 +: 4]} + borrow;
                    if (digit_a < digit_b) begin
                        sub_coin_bcd[n*4 +: 4] = digit_a + 5'd10 - digit_b;
                        borrow = 1'b1;
                    end else begin
                        sub_coin_bcd[n*4 +: 4] = digit_a - digit_b;
                        borrow = 1'b0;
                    end
                end
            end
        end
    endfunction

    function has_breakable_bricks;
        input [47:0] grid;
        integer k;
        begin
            has_breakable_bricks = 1'b0;
            for (k = 0; k < 24; k = k + 1) begin
                if (grid[k*2 +: 2] == 2'b01 || grid[k*2 +: 2] == 2'b10)
                    has_breakable_bricks = 1'b1;
            end
        end
    endfunction

    // Kiem tra 1 diem (px, py) co nam trong vien gach nao khong
    function [5:0] check_point_brick;
        input [9:0]  px;
        input [9:0]  py;
        input [47:0] grid;
        reg [2:0] col;
        reg [1:0] row;
        reg in_c, in_r;
        reg [4:0] idx;
        reg [1:0] btype;
        begin
            in_c = 1'b1;
            if      (px >= 10'd130 && px < 10'd174) col = 3'd0;
            else if (px >= 10'd178 && px < 10'd222) col = 3'd1;
            else if (px >= 10'd226 && px < 10'd270) col = 3'd2;
            else if (px >= 10'd274 && px < 10'd318) col = 3'd3;
            else if (px >= 10'd322 && px < 10'd366) col = 3'd4;
            else if (px >= 10'd370 && px < 10'd414) col = 3'd5;
            else if (px >= 10'd418 && px < 10'd462) col = 3'd6;
            else if (px >= 10'd466 && px < 10'd510) col = 3'd7;
            else begin col = 3'd0; in_c = 1'b0; end

            in_r = 1'b1;
            if      (py >= 10'd88  && py < 10'd104) row = 2'd0;
            else if (py >= 10'd108 && py < 10'd124) row = 2'd1;
            else if (py >= 10'd128 && py < 10'd144) row = 2'd2;
            else begin row = 2'd0; in_r = 1'b0; end

            if (in_c && in_r) begin
                idx   = {row, col}; // row * 8 + col
                btype = grid[{idx, 1'b0} +: 2];
                check_point_brick = {(btype != 2'b00), row, col};
            end else begin
                check_point_brick = 6'd0;
            end
        end
    endfunction

    // Kiem tra 4 goc cua bong 8x8 tai vi tri (bx, by)
    function [5:0] check_box_brick;
        input [9:0]  bx;
        input [9:0]  by;
        input [47:0] grid;
        reg [5:0] c0, c1, c2, c3;
        begin
            c0 = check_point_brick(bx,         by,         grid);
            c1 = check_point_brick(bx + 10'd7, by,         grid);
            c2 = check_point_brick(bx,         by + 10'd7, grid);
            c3 = check_point_brick(bx + 10'd7, by + 10'd7, grid);
            if      (c0[5]) check_box_brick = c0;
            else if (c1[5]) check_box_brick = c1;
            else if (c2[5]) check_box_brick = c2;
            else            check_box_brick = c3;
        end
    endfunction

    reg signed [4:0] vx, vy;
    wire signed [10:0] next_bx_s = $signed({1'b0, ball_x}) + vx;
    wire signed [10:0] next_by_s = $signed({1'b0, ball_y}) + vy;
    wire [9:0] next_bx = next_bx_s[9:0];
    wire [9:0] next_by = next_by_s[9:0];
    wire [9:0] ball_cx = next_bx + 10'd4;

    wire [5:0] hit_x_res = check_box_brick(next_bx, ball_y, brick_grid);
    wire [5:0] hit_y_res = check_box_brick(ball_x, next_by, brick_grid);
    wire       brick_hit_x = hit_x_res[5];
    wire       brick_hit_y = hit_y_res[5];
    wire [4:0] idx_x = hit_x_res[4:0];
    wire [4:0] idx_y = hit_y_res[4:0];
    wire [1:0] type_x = brick_grid[{idx_x, 1'b0} +: 2];
    wire [1:0] type_y = brick_grid[{idx_y, 1'b0} +: 2];

    reg [9:0] next_paddle_x;
    always @(*) begin
        next_paddle_x = paddle_x;
        if (move_right && !move_left) begin
            if (paddle_x + paddle_w + PADDLE_SPEED <= WALL_RIGHT)
                next_paddle_x = paddle_x + PADDLE_SPEED;
            else next_paddle_x = WALL_RIGHT - paddle_w;
        end else if (move_left && !move_right) begin
            if (paddle_x >= WALL_LEFT + PADDLE_SPEED)
                next_paddle_x = paddle_x - PADDLE_SPEED;
            else next_paddle_x = WALL_LEFT;
        end
    end

    wire [9:0] paddle_hit_offset = (ball_cx >= next_paddle_x) ?
                                  (ball_cx - next_paddle_x) : 10'd0;

    wire [6:0] zone_w = (paddle_w == PADDLE_W_EXP) ? 7'd24 : 7'd16;

    reg [9:0] expand_timer;
    reg [2:0] prev_state_shop;

    reg [3:0] ball_owned, bg_owned, pad_owned;

    assign shop_preview_owned =
        (shop_cursor == 2'd0) ? ball_owned[shop_preview_idx] :
        (shop_cursor == 2'd1) ? bg_owned[shop_preview_idx] :
        (shop_cursor == 2'd2) ? pad_owned[shop_preview_idx] : 1'b0;

    wire [15:0] score_after_bonus = effect_bonus_score ?
                                     add_score_tens(score_bcd, 4'd5) : score_bcd;

    wire [15:0] coin_after_bonus = effect_bonus_score ?
                              add_score_tens(coin_bcd, 4'd5) : coin_bcd;

    wire hit_breakable_x = brick_hit_x && (type_x == 2'b01 || type_x == 2'b10);
    wire hit_breakable_y = brick_hit_y && (type_y == 2'b01 || type_y == 2'b10);

    reg [47:0] grid_after_hit;

    always @(*) begin
        grid_after_hit = brick_grid;
        if (hit_breakable_x)
            grid_after_hit[{idx_x, 1'b0} +: 2] = (type_x == 2'b10) ? 2'b01 : 2'b00;
        else if (hit_breakable_y)
            grid_after_hit[{idx_y, 1'b0} +: 2] = (type_y == 2'b10) ? 2'b01 : 2'b00;
    end

    always @(posedge clk_100mhz or posedge reset) begin
        if (reset) begin
            game_state         <= STATE_IDLE;
            prev_state_shop    <= STATE_IDLE;
            paddle_x           <= 10'd280;
            paddle_w           <= PADDLE_W_DEF;
            expand_timer       <= 10'd0;
            ball_x             <= 10'd316;
            ball_y             <= 10'd380;
            vx                 <= 5'sd2;
            vy                 <= -5'sd2;
            lives              <= 3'd3;
            level              <= 4'd1;
            score_bcd          <= 16'h0000;
            high_score_bcd     <= 16'h0000;
            coin_bcd           <= 16'h0000;
            brick_grid         <= get_level_bricks(4'd1);
            brick_broken_pulse <= 1'b0;
            spawn_x            <= 10'd0;
            spawn_y            <= 10'd0;
            shop_cursor        <= 2'd0;
            shop_preview       <= 1'b0;
            shop_preview_idx   <= 2'd0;
            ball_owned         <= 4'b0001;
            bg_owned           <= 4'b0001;
            pad_owned          <= 4'b0001;
            ball_color_sel     <= 2'd0;
            bg_color_sel       <= 2'd0;
            paddle_color_sel   <= 2'd0;
        end else begin
            brick_broken_pulse <= 1'b0;

            // Cap nhat high score lien tuc
            if (score_bcd > high_score_bcd)
                high_score_bcd <= score_bcd;

            // Nhan hieu ung vat pham
            if (effect_extra_life && lives < 3'd5)
                lives <= lives + 3'd1;

            if (effect_bonus_score) begin
                score_bcd <= score_after_bonus;
                coin_bcd <= coin_after_bonus;
            end
            
            if (effect_expand_paddle) begin
                paddle_w     <= PADDLE_W_EXP;
                expand_timer <= 10'd600;
                if (paddle_x + PADDLE_W_EXP > WALL_RIGHT)
                    paddle_x <= WALL_RIGHT - PADDLE_W_EXP;
            end

            if (shop_combo_pulse &&
                (game_state == STATE_IDLE ||
                 game_state == STATE_PAUSE ||
                 game_state == STATE_SHOP)) begin

                if (game_state == STATE_SHOP) begin
                    if (shop_preview)
                        shop_preview <= 1'b0; 
                    else
                        game_state <= prev_state_shop;
                end else begin
                    prev_state_shop  <= game_state;
                    shop_cursor      <= 2'd0;
                    shop_preview     <= 1'b0;
                    shop_preview_idx <= 2'd0;
                    game_state       <= STATE_SHOP;
                end
            end else if (game_state == STATE_SHOP) begin

                if (shop_preview) begin
                    if (right_pulse)
                        shop_preview_idx <= shop_preview_idx + 2'd1;

                    else if (left_pulse)
                        shop_preview_idx <= shop_preview_idx - 2'd1;

                    else if (pause_pulse) begin
                            if (shop_preview_owned ||
                                coin_after_bonus >= shop_price_bcd) begin

                            if (!shop_preview_owned)
                                coin_bcd <= sub_coin_bcd(
                                    coin_after_bonus,
                                    shop_price_bcd
                                );
                            case (shop_cursor)
                                2'd0: begin
                                    ball_owned[shop_preview_idx] <= 1'b1;
                                    ball_color_sel <= shop_preview_idx;
                                end

                                2'd1: begin
                                    bg_owned[shop_preview_idx] <= 1'b1;
                                    bg_color_sel <= shop_preview_idx;
                                end

                                2'd2: begin
                                    pad_owned[shop_preview_idx] <= 1'b1;
                                    paddle_color_sel <= shop_preview_idx;
                                end

                                default: ;
                            endcase

                            shop_preview <= 1'b0;
                        end
                    end
                end else begin

                    if (right_pulse)
                        shop_cursor <= shop_cursor + 2'd1;

                    else if (left_pulse)
                        shop_cursor <= shop_cursor - 2'd1;

                    else if (pause_pulse) begin
                        if (shop_cursor == 2'd3)
                            game_state <= prev_state_shop;
                        else begin
                            shop_preview <= 1'b1;
                            case (shop_cursor)
                                2'd0: shop_preview_idx <= ball_color_sel;
                                2'd1: shop_preview_idx <= bg_color_sel;
                                2'd2: shop_preview_idx <= paddle_color_sel;
                                default: shop_preview_idx <= 2'd0;
                            endcase
                        end
                    end
                end

            end else if (pause_pulse) begin

                // Nut BTN2 Start / Pause / Restart
                case (game_state)
                    STATE_IDLE:  game_state <= STATE_PLAY;
                    STATE_PLAY:  game_state <= STATE_PAUSE;
                    STATE_PAUSE: game_state <= STATE_PLAY;

                    STATE_LEVEL_COMPLETE: begin
                        level        <= level + 4'd1;
                        brick_grid   <= get_level_bricks(level + 4'd1);
                        game_state   <= STATE_IDLE;
                        ball_x       <= paddle_x + (PADDLE_W_DEF >> 1) - 10'd4;
                        ball_y       <= PADDLE_Y_TOP - BALL_SIZE;
                        vx           <= (level == 4'd1) ? 5'sd2 : 5'sd3;
                        vy           <= -5'sd3;
                    end

                    STATE_GAME_OVER, STATE_WIN: begin
                        game_state   <= STATE_IDLE;
                        paddle_x     <= 10'd280;
                        paddle_w     <= PADDLE_W_DEF;
                        expand_timer <= 10'd0;
                        ball_x       <= 10'd316;
                        ball_y       <= 10'd380;
                        vx           <= 5'sd2;
                        vy           <= -5'sd2;
                        lives        <= 3'd3;
                        level        <= 4'd1;
                        score_bcd    <= 16'h0000;
                        brick_grid   <= get_level_bricks(4'd1);
                    end

                    default: game_state <= STATE_IDLE;
                endcase

            end else if (frame_tick) begin

                if (game_state == STATE_PLAY &&
                    expand_timer > 10'd0 &&
                    !effect_expand_paddle) begin

                    if (expand_timer == 10'd1) begin
                        expand_timer <= 10'd0;
                        paddle_w     <= PADDLE_W_DEF;
                    end else begin
                        expand_timer <= expand_timer - 10'd1;
                    end
                end

                if ((game_state == STATE_IDLE || game_state == STATE_PLAY) &&
                    !effect_expand_paddle)
                    paddle_x <= next_paddle_x;

                if (game_state == STATE_IDLE) begin
                    ball_x <= next_paddle_x + (paddle_w >> 1) - 10'd4;
                    ball_y <= PADDLE_Y_TOP - BALL_SIZE;

                end else if (game_state == STATE_PLAY) begin

                    if (next_by + BALL_SIZE >= LAVA_Y_TOP) begin

                        // Roi xuong lava
                        paddle_w     <= PADDLE_W_DEF;
                        expand_timer <= 10'd0;

                        if (lives > 3'd1 || effect_extra_life) begin
                            lives      <= (effect_extra_life && lives < 3'd5) ?
                                          lives : lives - 3'd1;

                            game_state <= STATE_IDLE;
                            ball_x     <= next_paddle_x + (PADDLE_W_DEF >> 1) - 10'd4;
                            ball_y     <= PADDLE_Y_TOP - BALL_SIZE;
                            vx         <= (level == 4'd3) ? 5'sd3 : 5'sd2;
                            vy         <= (level == 4'd1) ? -5'sd2 : -5'sd3;

                        end else begin
                            lives      <= 3'd0;
                            game_state <= STATE_GAME_OVER;
                        end

                    end else begin

                        if (next_bx_s <= $signed({1'b0, WALL_LEFT})) begin
                            ball_x <= WALL_LEFT;
                            vx     <= -vx;

                        end else if (next_bx + BALL_SIZE >= WALL_RIGHT) begin
                            ball_x <= WALL_RIGHT - BALL_SIZE;
                            vx     <= -vx;

                        end else if (brick_hit_x) begin
                            ball_x <= ball_x;
                            vx     <= -vx;

                        end else begin
                            ball_x <= next_bx;
                        end

                        if (next_by_s <= $signed({1'b0, WALL_TOP})) begin
                            ball_y <= WALL_TOP;
                            vy     <= -vy;

                        end else if ((vy > 0) &&
                                     (next_by + BALL_SIZE >= PADDLE_Y_TOP) &&
                                     (ball_y + BALL_SIZE <= PADDLE_Y_TOP + 10'd6) &&
                                     (next_bx + BALL_SIZE >= next_paddle_x) &&
                                     (next_bx <= next_paddle_x + paddle_w)) begin

                            ball_y <= PADDLE_Y_TOP - BALL_SIZE;

                            if (paddle_hit_offset < zone_w) begin
                                vx <= -5'sd3;
                                vy <= -5'sd2;

                            end else if (paddle_hit_offset < (zone_w * 2)) begin
                                vx <= -5'sd2;
                                vy <= -5'sd3;

                            end else if (paddle_hit_offset < (zone_w * 3)) begin
                                vx <= (vx >= 0) ? 5'sd1 : -5'sd1;
                                vy <= -5'sd3;

                            end else if (paddle_hit_offset < (zone_w * 4)) begin
                                vx <= 5'sd2;
                                vy <= -5'sd3;

                            end else begin
                                vx <= 5'sd3;
                                vy <= -5'sd2;
                            end

                        end else if (brick_hit_y) begin
                            ball_y <= ball_y; 
                            vy     <= -vy;

                        end else begin
                            ball_y <= next_by;
                        end

                        if (hit_breakable_x || hit_breakable_y) begin

                            brick_grid <= grid_after_hit;
                            score_bcd <= add_score_tens(score_after_bonus, 4'd1);

                            if ((hit_breakable_x && type_x == 2'b01) ||
                                (!hit_breakable_x && hit_breakable_y &&
                                 type_y == 2'b01)) begin
                                 
                                coin_bcd <= add_score_tens(coin_after_bonus, 4'd1);
                                brick_broken_pulse <= 1'b1;

                                spawn_x <= 10'd130 +
                                           ((hit_breakable_x ?
                                             hit_x_res[2:0] :
                                             hit_y_res[2:0]) * 10'd48);

                                spawn_y <= 10'd88 +
                                           ((hit_breakable_x ?
                                             hit_x_res[4:3] :
                                             hit_y_res[4:3]) * 10'd20);
                            end
                        end

                                if (!has_breakable_bricks(grid_after_hit)) begin
                        paddle_w     <= PADDLE_W_DEF;
                        expand_timer <= 10'd0;
                    
                        if (level < 4'd3)
                            game_state <= STATE_LEVEL_COMPLETE;
                        else
                            game_state <= STATE_WIN;
                    end
                    end
                end
            end
        end
    end

endmodule