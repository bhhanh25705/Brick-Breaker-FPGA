`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/17/2026 01:23:03 PM
// Design Name: 
// Module Name: video_renderer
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

module video_renderer (
    input wire video_on,
    input wire [9:0] x,
    input wire [9:0] y,

    input wire [9:0]  paddle_x,
    input wire [7:0]  paddle_w,
    input wire [9:0]  ball_x,
    input wire [9:0]  ball_y,
    input wire [47:0] brick_grid,
    input wire [2:0]  lives,
    input wire [3:0]  level,
    input wire [15:0] score_bcd,
    input wire [15:0] high_score_bcd,
    input wire [15:0] coin_bcd,
    input wire [2:0]  game_state,

    input wire [1:0]  shop_cursor,
    input wire        shop_preview,
    input wire [1:0]  shop_preview_idx,
    input wire        shop_preview_owned,
    input wire [15:0] shop_price_bcd,
    input wire [1:0]  ball_color_sel,
    input wire [1:0]  bg_color_sel,
    input wire [1:0]  paddle_color_sel,

    input wire        pu_active,
    input wire [9:0]  pu_x,
    input wire [9:0]  pu_y,
    input wire [1:0]  pu_type,

    output reg [3:0] VGA_R,
    output reg [3:0] VGA_G,
    output reg [3:0] VGA_B
);

    localparam [11:0] COLOR_BLACK       = 12'h000;
    localparam [11:0] COLOR_OUTER       = 12'h112; 
    localparam [11:0] COLOR_WHITE       = 12'hFFF;
    localparam [11:0] COLOR_WALL        = 12'hAAA;
    localparam [11:0] COLOR_LAVA        = 12'hF30;
    localparam [11:0] COLOR_BRICK_NORM  = 12'hF22;
    localparam [11:0] COLOR_BRICK_HARD  = 12'hFD0;
    localparam [11:0] COLOR_BRICK_CEM   = 12'h777;
    localparam [11:0] COLOR_HUD_ICON    = 12'hF46;
    localparam [11:0] COLOR_GOLD        = 12'hFD0;

    localparam HUD_H        = 10'd40;
    localparam WALL_LEFT_X  = 10'd100;
    localparam WALL_IN_L    = 10'd116;
    localparam WALL_IN_R    = 10'd524;
    localparam WALL_RIGHT_X = 10'd540;
    localparam WALL_TOP_Y   = 10'd56;
    localparam WALL_IN_T    = 10'd72;
    localparam LAVA_Y_TOP   = 10'd416;
    localparam LAVA_Y_BOT   = 10'd432;

    localparam PADDLE_Y_TOP = 10'd388;
    localparam PADDLE_H     = 10'd12;
    localparam BALL_SIZE    = 10'd8;
    localparam PU_SIZE      = 10'd12;

    localparam BRICK_X0     = 10'd130;
    localparam BRICK_Y0     = 10'd88;
    localparam BRICK_W      = 10'd44;
    localparam BRICK_H      = 10'd16;
    localparam BRICK_STEP_X = 10'd48;
    localparam BRICK_STEP_Y = 10'd20;

    function [11:0] ball_rgb;
        input [1:0] idx;
        begin
            case (idx)
                2'd0: ball_rgb = 12'hFFF; // White
                2'd1: ball_rgb = 12'h238; // Navy Blue
                2'd2: ball_rgb = 12'hA64; // Brown
                2'd3: ball_rgb = 12'hF6C; // Pink
                default: ball_rgb = 12'hFFF;
            endcase
        end
    endfunction

function [11:0] bg_rgb;
    input [1:0] idx;
    begin
        case (idx)
            2'd0: bg_rgb = 12'h124; // Dark Navy
            2'd1: bg_rgb = 12'h314; // Dark Purple
            2'd2: bg_rgb = 12'h8AC; // Light Blue
            2'd3: bg_rgb = 12'hCB8; // Sand Beige
            default: bg_rgb = 12'h124;
        endcase
    end
endfunction

function [11:0] pad_rgb;
    input [1:0] idx;
    begin
        case (idx)
            2'd0: pad_rgb = 12'h58B; // Steel Blue
            2'd1: pad_rgb = 12'hFD0; // Light Yellow
            2'd2: pad_rgb = 12'hA33; // Dark Red
            2'd3: pad_rgb = 12'h276; // Dark Teal
            default: pad_rgb = 12'h58B;
        endcase
    end
endfunction

wire [1:0] level_bg_sel = bg_color_sel;
wire [1:0] preview_bg_sel = shop_preview_idx;

    wire [11:0] ball_color = ball_rgb(ball_color_sel);
    wire [11:0] bg_color = bg_rgb(level_bg_sel);
    wire [11:0] paddle_color = pad_rgb(paddle_color_sel);

    wire [11:0] shop_ball_color =
        (shop_preview && shop_cursor == 2'd0)
        ? ball_rgb(shop_preview_idx) : ball_color;

    wire [11:0] shop_bg_color =
        (shop_preview && shop_cursor == 2'd1)
        ? bg_rgb(preview_bg_sel) : bg_color;

    wire [11:0] shop_pad_color =
        (shop_preview && shop_cursor == 2'd2)
        ? pad_rgb(shop_preview_idx) : paddle_color;

    wire shop_preview_equipped =
        (shop_cursor == 2'd0) ? (shop_preview_idx == ball_color_sel) :
        (shop_cursor == 2'd1) ? (shop_preview_idx == bg_color_sel) :
        (shop_cursor == 2'd2) ? (shop_preview_idx == paddle_color_sel) : 1'b0;

    wire is_hud_area  = (y < HUD_H);
    wire in_play_x    = (x >= WALL_IN_L) && (x < WALL_IN_R);
    wire in_play_y    = (y >= WALL_IN_T) && (y < LAVA_Y_TOP);
    wire in_playfield = in_play_x && in_play_y;

    wire is_top_wall =
        (y >= WALL_TOP_Y) && (y < WALL_IN_T) &&
        (x >= WALL_LEFT_X) && (x < WALL_RIGHT_X);

    wire is_left_wall =
        (y >= WALL_IN_T) && (y < LAVA_Y_BOT) &&
        (x >= WALL_LEFT_X) && (x < WALL_IN_L);

    wire is_right_wall =
        (y >= WALL_IN_T) && (y < LAVA_Y_BOT) &&
        (x >= WALL_IN_R) && (x < WALL_RIGHT_X);

    wire is_wall = is_top_wall || is_left_wall || is_right_wall;

    wire is_lava =
        (y >= LAVA_Y_TOP) && (y < LAVA_Y_BOT) && in_play_x;

    wire is_paddle =
        (x >= paddle_x) && (x < paddle_x + paddle_w) &&
        (y >= PADDLE_Y_TOP) && (y < PADDLE_Y_TOP + PADDLE_H);

    wire is_ball =
        (x >= ball_x) && (x < ball_x + BALL_SIZE) &&
        (y >= ball_y) && (y < ball_y + BALL_SIZE);

    wire is_pu_box =
        pu_active && (x >= pu_x) && (x < pu_x + PU_SIZE) &&
        (y >= pu_y) && (y < pu_y + PU_SIZE);

    wire is_pu_border =
        is_pu_box && ((x == pu_x) ||
        (x == pu_x + PU_SIZE - 10'd1) ||
        (y == pu_y) ||
        (y == pu_y + PU_SIZE - 10'd1));

    wire in_brick_zone =
        (x >= BRICK_X0) && (x < BRICK_X0 + 10'd384) &&
        (y >= BRICK_Y0) && (y < BRICK_Y0 + 10'd60);

    wire [9:0] rel_bx = x - BRICK_X0;
    wire [9:0] rel_by = y - BRICK_Y0;

    wire [2:0] brick_col = rel_bx / BRICK_STEP_X;
    wire [1:0] brick_row = rel_by / BRICK_STEP_Y;

    wire [5:0] local_bx = rel_bx % BRICK_STEP_X;
    wire [4:0] local_by = rel_by % BRICK_STEP_Y;

    wire inside_brick_body =
        in_brick_zone && (local_bx < BRICK_W) && (local_by < BRICK_H);

    wire [4:0] brick_idx = {brick_row, brick_col};

    wire [1:0] brick_type =
        inside_brick_body ? brick_grid[{brick_idx, 1'b0} +: 2] : 2'b00;

    wire is_brick = (brick_type != 2'b00);

    reg is_life_icon;

    always @(*) begin
        is_life_icon = 1'b0;

        if (y >= 10'd12 && y < 10'd28) begin
            if ((lives >= 3'd1) && (x >= 10'd500 && x < 10'd516))
                is_life_icon = 1'b1;

            if ((lives >= 3'd2) && (x >= 10'd524 && x < 10'd540))
                is_life_icon = 1'b1;

            if ((lives >= 3'd3) && (x >= 10'd548 && x < 10'd564))
                is_life_icon = 1'b1;

            if ((lives >= 3'd4) && (x >= 10'd572 && x < 10'd588))
                is_life_icon = 1'b1;

            if ((lives >= 3'd5) && (x >= 10'd596 && x < 10'd612))
                is_life_icon = 1'b1;
        end
    end

    wire is_hud_digit, is_hi_digit, is_coin_digit;

    hud_digits_renderer hud_digits_inst (
        .x(x),
        .y(y),
        .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd),
        .coin_bcd(coin_bcd),
        .level(level),
        .pixel_on(is_hud_digit),
        .hi_pixel_on(is_hi_digit),
        .coin_pixel_on(is_coin_digit)
    );

    wire [9:0] coin_label_rel = x - 10'd334;
    wire [1:0] coin_label_idx = coin_label_rel / 10'd12;
    wire [3:0] coin_label_dx = coin_label_rel % 10'd12;
    wire [2:0] coin_label_row = (y - 10'd13) >> 1;
    wire [2:0] coin_label_col = 3'd4 - (coin_label_dx >> 1);

    reg [7:0] coin_label_ch;

    always @(*) begin
        case (coin_label_idx)
            2'd0: coin_label_ch = "C";
            2'd1: coin_label_ch = "O";
            2'd2: coin_label_ch = "I";
            default: coin_label_ch = "N";
        endcase
    end

    wire [4:0] coin_label_font;

    font_5x7 coin_label_inst (
        .ch(coin_label_ch),
        .row_bit(coin_label_row),
        .font_row(coin_label_font)
    );

    wire is_coin_label =
        (x >= 10'd334 && x < 10'd382 &&
         y >= 10'd13 && y < 10'd27 &&
         coin_label_dx < 10) &&
         coin_label_font[coin_label_col];

    wire is_status_text;

    status_text_renderer status_txt_inst (
        .x(x),
        .y(y),
        .game_state(game_state),
        .pixel_on(is_status_text)
    );

    wire is_shop_box =
        (game_state == 3'd5) &&
        (x >= 10'd130 && x < 10'd510) &&
        (y >= 10'd150 && y < 10'd330);

    wire is_shop_border =
        is_shop_box &&
        ((x < 10'd133) ||
         (x >= 10'd507) ||
         (y < 10'd153) ||
         (y >= 10'd327));

    wire is_shop_text, is_shop_price;
    wire is_shop_swatch;
    wire [11:0] shop_swatch_color;

    shop_ui_renderer shop_ui_inst (
        .x(x),
        .y(y),
        .game_state(game_state),
        .shop_cursor(shop_cursor),
        .shop_preview(shop_preview),
        .shop_preview_owned(shop_preview_owned),
        .shop_price_bcd(shop_price_bcd),
        .shop_preview_equipped(shop_preview_equipped),
        .ball_color(shop_ball_color),
        .bg_color(shop_bg_color),
        .paddle_color(shop_pad_color),
        .text_on(is_shop_text),
        .price_on(is_shop_price),
        .swatch_on(is_shop_swatch),
        .swatch_color(shop_swatch_color)
    );

    reg [11:0] pixel_color;

    always @(*) begin
        if (!video_on) begin
            pixel_color = COLOR_BLACK;

        end else if (is_hud_area) begin

            if (is_life_icon)
                pixel_color = COLOR_HUD_ICON;
            else if (is_coin_digit || is_coin_label)
                pixel_color = 12'h3F3;
            else if (is_hi_digit)
                pixel_color = COLOR_GOLD;
            else if (is_hud_digit)
                pixel_color = COLOR_WHITE;
            else
                pixel_color = COLOR_BLACK;

        end else if (is_shop_box) begin

            if (is_shop_border)
                pixel_color = COLOR_WHITE;

            else if (is_shop_swatch)
                pixel_color = shop_swatch_color;

            else if (is_shop_price)
                pixel_color =
                    (shop_preview_owned || coin_bcd >= shop_price_bcd)
                    ? 12'h3F3 : 12'hF44;

            else if (is_shop_text)
                pixel_color = COLOR_GOLD;

            else
                pixel_color = 12'h113;

end else if (is_status_text) begin
            case (game_state)
                3'd3: pixel_color = 12'hF33;
                3'd4: pixel_color = 12'h3F3;
                default: pixel_color = 12'hFF4;
            endcase

end else if (is_ball) begin
            pixel_color = ball_color;

        end else if (is_pu_box) begin

            if (is_pu_border)
                pixel_color = COLOR_WHITE;
            else begin
                case (pu_type)
                    2'b01: pixel_color = 12'hF46;
                    2'b10: pixel_color = 12'h0BF;
                    default: pixel_color = 12'hFE0;
                endcase
            end

        end else if (is_paddle) begin
            pixel_color = paddle_color;

        end else if (is_wall) begin
            pixel_color = COLOR_WALL;

        end else if (is_lava) begin
            pixel_color = COLOR_LAVA;

        end else if (is_brick) begin
            case (brick_type)
                2'b01: pixel_color = COLOR_BRICK_NORM;
                2'b10: pixel_color = COLOR_BRICK_HARD;
                2'b11: pixel_color = COLOR_BRICK_CEM;
                default: pixel_color = bg_color;
            endcase

        end else if (in_playfield) begin
            pixel_color = bg_color;

        end else begin
            pixel_color = COLOR_OUTER;
        end
    end

    always @(*) begin
        VGA_R = pixel_color[11:8];
        VGA_G = pixel_color[7:4];
        VGA_B = pixel_color[3:0];
    end

endmodule

module hud_digits_renderer (
    input wire [9:0] x,
    input wire [9:0] y,
    input wire [15:0] score_bcd,
    input wire [15:0] high_score_bcd,
    input wire [15:0] coin_bcd,
    input wire [3:0] level,
    output reg pixel_on,
    output reg hi_pixel_on,
    output reg coin_pixel_on
);

    reg [3:0] digit_val;
    reg [9:0] dx;

    wire [9:0] dy = y - 10'd8;

    reg in_box, is_hi, is_coin;

    always @(*) begin
        in_box    = 1'b0;
        is_hi     = 1'b0;
        is_coin   = 1'b0;
        digit_val = 4'd0;
        dx        = 10'd0;

        if (y >= 10'd8 && y < 10'd32) begin

            if (x >= 10'd20 && x < 10'd34) begin
                in_box = 1'b1;
                digit_val = score_bcd[15:12];
                dx = x - 10'd20;
            end else if (x >= 10'd38 && x < 10'd52) begin
                in_box = 1'b1;
                digit_val = score_bcd[11:8];
                dx = x - 10'd38;
            end else if (x >= 10'd56 && x < 10'd70) begin
                in_box = 1'b1;
                digit_val = score_bcd[7:4];
                dx = x - 10'd56;
            end else if (x >= 10'd74 && x < 10'd88) begin
                in_box = 1'b1;
                digit_val = score_bcd[3:0];
                dx = x - 10'd74;
            end

            else if (x >= 10'd150 && x < 10'd164) begin
                in_box = 1'b1;
                is_hi = 1'b1;
                digit_val = high_score_bcd[15:12];
                dx = x - 10'd150;
            end else if (x >= 10'd168 && x < 10'd182) begin
                in_box = 1'b1;
                is_hi = 1'b1;
                digit_val = high_score_bcd[11:8];
                dx = x - 10'd168;
            end else if (x >= 10'd186 && x < 10'd200) begin
                in_box = 1'b1;
                is_hi = 1'b1;
                digit_val = high_score_bcd[7:4];
                dx = x - 10'd186;
            end else if (x >= 10'd204 && x < 10'd218) begin
                in_box = 1'b1;
                is_hi = 1'b1;
                digit_val = high_score_bcd[3:0];
                dx = x - 10'd204;
            end

            else if (x >= 10'd296 && x < 10'd310) begin
                in_box = 1'b1;
                digit_val = level;
                dx = x - 10'd296;
            end else if (x >= 10'd386 && x < 10'd400) begin
                in_box = 1'b1;
                is_coin = 1'b1;
                digit_val = coin_bcd[15:12];
                dx = x - 10'd386;
            end else if (x >= 10'd404 && x < 10'd418) begin
                in_box = 1'b1;
                is_coin = 1'b1;
                digit_val = coin_bcd[11:8];
                dx = x - 10'd404;
            end else if (x >= 10'd422 && x < 10'd436) begin
                in_box = 1'b1;
                is_coin = 1'b1;
                digit_val = coin_bcd[7:4];
                dx = x - 10'd422;
            end else if (x >= 10'd440 && x < 10'd454) begin
                in_box = 1'b1;
                is_coin = 1'b1;
                digit_val = coin_bcd[3:0];
                dx = x - 10'd440;
            end
        end
    end

    reg [6:0] seg;

    always @(*) begin
        case (digit_val)
            4'd0: seg = 7'b1111110;
            4'd1: seg = 7'b0110000;
            4'd2: seg = 7'b1101101;
            4'd3: seg = 7'b1111001;
            4'd4: seg = 7'b0110011;
            4'd5: seg = 7'b1011011;
            4'd6: seg = 7'b1011111;
            4'd7: seg = 7'b1110000;
            4'd8: seg = 7'b1111111;
            4'd9: seg = 7'b1111011;
            default: seg = 7'b0000000;
        endcase
    end

    wire seg_a = seg[6] && (dy < 10'd3);
    wire seg_g = seg[0] && (dy >= 10'd10 && dy < 10'd13);
    wire seg_d = seg[3] && (dy >= 10'd21);
    wire seg_f = seg[1] && (dx < 10'd3) && (dy < 10'd12);
    wire seg_e = seg[2] && (dx < 10'd3) && (dy >= 10'd12);
    wire seg_b = seg[5] && (dx >= 10'd11) && (dy < 10'd12);
    wire seg_c = seg[4] && (dx >= 10'd11) && (dy >= 10'd12);

    wire seg_on = in_box &&
        (seg_a || seg_b || seg_c || seg_d || seg_e || seg_f || seg_g);

    always @(*) begin
        pixel_on      = seg_on && !is_hi && !is_coin;
        coin_pixel_on = seg_on && is_coin;
        hi_pixel_on   = seg_on && is_hi;
    end

endmodule

module status_text_renderer (
    input wire [9:0] x,
    input wire [9:0] y,
    input wire [2:0] game_state,
    output reg pixel_on
);

    wire in_text_y =
        (y >= 10'd220) && (y < 10'd248) &&
        (game_state == 3'd0 ||
         game_state == 3'd2 ||
         game_state == 3'd3 ||
         game_state == 3'd4 ||
         game_state == 3'd6);

    wire [9:0] text_x0 = (game_state == 3'd6) ? 10'd154 : 10'd214;
    wire [9:0] text_x1 = (game_state == 3'd6) ? 10'd490 : 10'd426;

    wire [9:0] rel_x = x - text_x0;
    wire [2:0] row_bit = (y - 10'd220) >> 2;

    reg [3:0] char_idx;
    reg [4:0] local_cx;
    reg in_char;

    always @(*) begin
        in_char  = 1'b0;
        char_idx = 4'd0;
        local_cx = 5'd0;

        if (in_text_y && x >= text_x0 && x < text_x1) begin
            char_idx = rel_x / 10'd24;
            local_cx = rel_x % 10'd24;

            if (local_cx < 5'd20)
                in_char = 1'b1;
        end
    end

    wire [2:0] col_bit = 3'd4 - (local_cx >> 2);

    reg [7:0] ch;

    always @(*) begin
        ch = " ";

        case (game_state)

            // START
            3'd0: case (char_idx)
                4'd2: ch="S";
                4'd3: ch="T";
                4'd4: ch="A";
                4'd5: ch="R";
                4'd6: ch="T";
                default: ch=" ";
            endcase

            // PAUSE
            3'd2: case (char_idx)
                4'd2: ch="P";
                4'd3: ch="A";
                4'd4: ch="U";
                4'd5: ch="S";
                4'd6: ch="E";
                default: ch=" ";
            endcase

            // GAME OVER
            3'd3: case (char_idx)
                4'd0: ch="G";
                4'd1: ch="A";
                4'd2: ch="M";
                4'd3: ch="E";
                4'd5: ch="O";
                4'd6: ch="V";
                4'd7: ch="E";
                4'd8: ch="R";
                default: ch=" ";
            endcase

            // WIN
            3'd4: case (char_idx)
                4'd3: ch="W";
                4'd4: ch="I";
                4'd5: ch="N";
                default: ch=" ";
            endcase

            // LEVEL COMPLETE
            3'd6: case (char_idx)
                4'd0: ch="L";
                4'd1: ch="E";
                4'd2: ch="V";
                4'd3: ch="E";
                4'd4: ch="L";
                4'd6: ch="C";
                4'd7: ch="O";
                4'd8: ch="M";
                4'd9: ch="P";
                4'd10: ch="L";
                4'd11: ch="E";
                4'd12: ch="T";
                4'd13: ch="E";
                default: ch=" ";
            endcase

            default: ch = " ";

        endcase
    end

    wire [4:0] font_row;

    font_5x7 font_inst (
        .ch(ch),
        .row_bit(row_bit),
        .font_row(font_row)
    );

    always @(*) begin
        pixel_on = in_char && font_row[col_bit];
    end

endmodule

// GIAO DIEN SHOP:
// SHOP / > BALL / > BACKGROUND / > PADDLE / > EXIT + O MAU XEM TRUOC

module shop_ui_renderer (
    input wire [9:0]  x,
    input wire [9:0]  y,
    input wire [2:0]  game_state,
    input wire [1:0]  shop_cursor,
    input wire        shop_preview,
    input wire        shop_preview_owned,
    input wire [15:0] shop_price_bcd,
    input wire        shop_preview_equipped,
    input wire [11:0] ball_color,
    input wire [11:0] bg_color,
    input wire [11:0] paddle_color,

    output reg        text_on,
    output reg        price_on,
    output reg        swatch_on,
    output reg [11:0] swatch_color
);

    reg [2:0] line_id;
    reg [2:0] row_bit;
    reg in_line;

    always @(*) begin
        in_line = 1'b0;
        line_id = 3'd0;
        row_bit = 3'd0;

        if (game_state == 3'd5) begin

            if (y >= 10'd165 && y < 10'd186) begin
                in_line = 1'b1;
                line_id = 3'd0;
                row_bit = (y - 10'd165) / 10'd3;

            end else if (y >= 10'd200 && y < 10'd221) begin
                in_line = 1'b1;
                line_id = 3'd1;
                row_bit = (y - 10'd200) / 10'd3;

            end else if (y >= 10'd230 && y < 10'd251) begin
                in_line = 1'b1;
                line_id = 3'd2;
                row_bit = (y - 10'd230) / 10'd3;

            end else if (y >= 10'd260 && y < 10'd281) begin
                in_line = 1'b1;
                line_id = 3'd3;
                row_bit = (y - 10'd260) / 10'd3;

            end else if (y >= 10'd290 && y < 10'd311) begin
                in_line = 1'b1;
                line_id = 3'd4;
                row_bit = (y - 10'd290) / 10'd3;
            end
        end
    end

    wire [9:0] rel_x = x - 10'd148;
    wire [3:0] char_idx = rel_x / 10'd18;
    wire [4:0] local_cx = rel_x % 10'd18;

    wire in_char =
        in_line &&
        (x >= 10'd148) &&
        (x < 10'd436) &&
        (local_cx < 5'd15);

    wire [2:0] col_bit = 3'd4 - (local_cx / 10'd3);

    reg [7:0] ch;

    wire selected_row =
        (line_id == 3'd1 && shop_cursor == 2'd0) ||
        (line_id == 3'd2 && shop_cursor == 2'd1) ||
        (line_id == 3'd3 && shop_cursor == 2'd2);

    always @(*) begin

        ch = " ";

        case (line_id)

            // SHOP / PREVIEW
            3'd0: begin
                if (shop_preview) begin
                    case (char_idx)
                        4'd6:  ch="P";
                        4'd7:  ch="R";
                        4'd8:  ch="E";
                        4'd9:  ch="V";
                        4'd10: ch="I";
                        4'd11: ch="E";
                        4'd12: ch="W";
                        default: ch=" ";
                    endcase
                end else begin
                    case (char_idx)
                        4'd8:  ch="S";
                        4'd9:  ch="H";
                        4'd10: ch="O";
                        4'd11: ch="P";
                        default: ch=" ";
                    endcase
                end
            end

            // BALL
            3'd1: case (char_idx)
                4'd0: ch=selected_row ? ">" : " ";
                4'd2: ch="B";
                4'd3: ch="A";
                4'd4: ch="L";
                4'd5: ch="L";
                default: ch=" ";
            endcase

            // BACKGROUND
            3'd2: case (char_idx)
                4'd0:  ch=selected_row ? ">" : " ";
                4'd2:  ch="B";
                4'd3:  ch="A";
                4'd4:  ch="C";
                4'd5:  ch="K";
                4'd6:  ch="G";
                4'd7:  ch="R";
                4'd8:  ch="O";
                4'd9:  ch="U";
                4'd10: ch="N";
                4'd11: ch="D";
                default: ch=" ";
            endcase

            // PADDLE
            3'd3: case (char_idx)
                4'd0: ch=selected_row ? ">" : " ";
                4'd2: ch="P";
                4'd3: ch="A";
                4'd4: ch="D";
                4'd5: ch="D";
                4'd6: ch="L";
                4'd7: ch="E";
                default: ch=" ";
            endcase

            // EXIT / BACK
            3'd4: begin
                if (shop_preview) begin
                    case (char_idx)
                        4'd0: ch="B";
                        4'd1: ch="A";
                        4'd2: ch="C";
                        4'd3: ch="K";
                        default: ch=" ";
                    endcase

                end else begin
                    case (char_idx)
                        4'd0: ch=(shop_cursor == 2'd3) ? ">" : " ";
                        4'd2: ch="E";
                        4'd3: ch="X";
                        4'd4: ch="I";
                        4'd5: ch="T";
                        default: ch=" ";
                    endcase
                end
            end

            default: ch=" ";

        endcase

        if (selected_row) begin

            if (!shop_preview) begin

            end else if (shop_preview_equipped) begin

                case (char_idx)
                    4'd12: ch="O";
                    4'd13: ch="N";
                    default: ;
                endcase

            end else if (shop_preview_owned) begin

                case (char_idx)
                    4'd12: ch="U";
                    4'd13: ch="S";
                    4'd14: ch="E";
                    default: ;
                endcase

            end else if (shop_price_bcd[11:8] != 4'd0) begin

                case (char_idx)
                    4'd12: ch=8'h30 + shop_price_bcd[11:8];
                    4'd13: ch=8'h30 + shop_price_bcd[7:4];
                    4'd14: ch=8'h30 + shop_price_bcd[3:0];
                    4'd15: ch="C";
                    default: ;
                endcase

            end else begin

                case (char_idx)
                    4'd12: ch=8'h30 + shop_price_bcd[7:4];
                    4'd13: ch=8'h30 + shop_price_bcd[3:0];
                    4'd14: ch="C";
                    default: ;
                endcase

            end
        end
    end

    wire [4:0] font_row;

    font_5x7 font_shop_inst (
        .ch(ch),
        .row_bit(row_bit),
        .font_row(font_row)
    );

    always @(*) begin

        price_on =
            in_char &&
            font_row[col_bit] &&
            selected_row &&
            shop_preview &&
            (char_idx >= 4'd12);

        text_on = in_char && font_row[col_bit] && !price_on;

        swatch_on    = 1'b0;
        swatch_color = 12'h000;

        if (in_line && x >= 10'd460 && x < 10'd500) begin

            if (line_id == 3'd1) begin
                swatch_on = 1'b1;
                swatch_color = ball_color;
            end

            if (line_id == 3'd2) begin
                swatch_on = 1'b1;
                swatch_color = bg_color;
            end

            if (line_id == 3'd3) begin
                swatch_on = 1'b1;
                swatch_color = paddle_color;
            end

            if (swatch_on &&
                (x == 10'd460 ||
                 x == 10'd499 ||
                 y == 10'd200 ||
                 y == 10'd220 ||
                 y == 10'd230 ||
                 y == 10'd250 ||
                 y == 10'd260 ||
                 y == 10'd280))

                swatch_color = 12'hFFF;
        end
    end

endmodule

module font_5x7 (
    input wire [7:0] ch,
    input wire [2:0] row_bit,
    output reg [4:0] font_row
);

    always @(*) begin

        font_row = 5'b00000;

        case (ch)

            "A": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b11111;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b10001;
            endcase

            "B": case (row_bit)
                3'd0: font_row=5'b11110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b11110;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b11110;
            endcase

            "D": case (row_bit)
                3'd0: font_row=5'b11110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b10001;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b11110;
            endcase

            "E": case (row_bit)
                3'd0: font_row=5'b11111;
                3'd1: font_row=5'b10000;
                3'd2: font_row=5'b10000;
                3'd3: font_row=5'b11110;
                3'd4: font_row=5'b10000;
                3'd5: font_row=5'b10000;
                3'd6: font_row=5'b11111;
            endcase

            "G": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10000;
                3'd3: font_row=5'b10111;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b01111;
            endcase

            "H": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b11111;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b10001;
            endcase

            "I": case (row_bit)
                3'd0: font_row=5'b11111;
                3'd1: font_row=5'b00100;
                3'd2: font_row=5'b00100;
                3'd3: font_row=5'b00100;
                3'd4: font_row=5'b00100;
                3'd5: font_row=5'b00100;
                3'd6: font_row=5'b11111;
            endcase

            "K": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b10010;
                3'd2: font_row=5'b10100;
                3'd3: font_row=5'b11000;
                3'd4: font_row=5'b10100;
                3'd5: font_row=5'b10010;
                3'd6: font_row=5'b10001;
            endcase

            "L": case (row_bit)
                3'd0: font_row=5'b10000;
                3'd1: font_row=5'b10000;
                3'd2: font_row=5'b10000;
                3'd3: font_row=5'b10000;
                3'd4: font_row=5'b10000;
                3'd5: font_row=5'b10000;
                3'd6: font_row=5'b11111;
            endcase

            "M": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b11011;
                3'd2: font_row=5'b10101;
                3'd3: font_row=5'b10101;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b10001;
            endcase

            "N": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b11001;
                3'd2: font_row=5'b10101;
                3'd3: font_row=5'b10011;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b10001;
            endcase

            "O": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b10001;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b01110;
            endcase

            "P": case (row_bit)
                3'd0: font_row=5'b11110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b11110;
                3'd4: font_row=5'b10000;
                3'd5: font_row=5'b10000;
                3'd6: font_row=5'b10000;
            endcase

            "R": case (row_bit)
                3'd0: font_row=5'b11110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b11110;
                3'd4: font_row=5'b10100;
                3'd5: font_row=5'b10010;
                3'd6: font_row=5'b10001;
            endcase

            "S": case (row_bit)
                3'd0: font_row=5'b01111;
                3'd1: font_row=5'b10000;
                3'd2: font_row=5'b10000;
                3'd3: font_row=5'b01110;
                3'd4: font_row=5'b00001;
                3'd5: font_row=5'b00001;
                3'd6: font_row=5'b11110;
            endcase

            "T": case (row_bit)
                3'd0: font_row=5'b11111;
                3'd1: font_row=5'b00100;
                3'd2: font_row=5'b00100;
                3'd3: font_row=5'b00100;
                3'd4: font_row=5'b00100;
                3'd5: font_row=5'b00100;
                3'd6: font_row=5'b00100;
            endcase

            "U": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b10001;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b01110;
            endcase

            "V": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b10001;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b01010;
                3'd6: font_row=5'b00100;
            endcase

            "W": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b10101;
                3'd4: font_row=5'b10101;
                3'd5: font_row=5'b11011;
                3'd6: font_row=5'b10001;
            endcase

            "X": case (row_bit)
                3'd0: font_row=5'b10001;
                3'd1: font_row=5'b01010;
                3'd2: font_row=5'b00100;
                3'd3: font_row=5'b00100;
                3'd4: font_row=5'b00100;
                3'd5: font_row=5'b01010;
                3'd6: font_row=5'b10001;
            endcase

            ">": case (row_bit)
                3'd0: font_row=5'b10000;
                3'd1: font_row=5'b01000;
                3'd2: font_row=5'b00100;
                3'd3: font_row=5'b00010;
                3'd4: font_row=5'b00100;
                3'd5: font_row=5'b01000;
                3'd6: font_row=5'b10000;
            endcase

            "0": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10011;
                3'd3: font_row=5'b10101;
                3'd4: font_row=5'b11001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b01110;
            endcase

            "3": case (row_bit)
                3'd0: font_row=5'b11110;
                3'd1: font_row=5'b00001;
                3'd2: font_row=5'b00001;
                3'd3: font_row=5'b01110;
                3'd4: font_row=5'b00001;
                3'd5: font_row=5'b00001;
                3'd6: font_row=5'b11110;
            endcase

            "1": case (row_bit)
                3'd0: font_row=5'b00100;
                3'd1: font_row=5'b01100;
                3'd2: font_row=5'b00100;
                3'd3: font_row=5'b00100;
                3'd4: font_row=5'b00100;
                3'd5: font_row=5'b00100;
                3'd6: font_row=5'b01110;
            endcase

            "2": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b00001;
                3'd3: font_row=5'b00010;
                3'd4: font_row=5'b00100;
                3'd5: font_row=5'b01000;
                3'd6: font_row=5'b11111;
            endcase

            "4": case (row_bit)
                3'd0: font_row=5'b00010;
                3'd1: font_row=5'b00110;
                3'd2: font_row=5'b01010;
                3'd3: font_row=5'b10010;
                3'd4: font_row=5'b11111;
                3'd5: font_row=5'b00010;
                3'd6: font_row=5'b00010;
            endcase

            "5": case (row_bit)
                3'd0: font_row=5'b11111;
                3'd1: font_row=5'b10000;
                3'd2: font_row=5'b10000;
                3'd3: font_row=5'b11110;
                3'd4: font_row=5'b00001;
                3'd5: font_row=5'b00001;
                3'd6: font_row=5'b11110;
            endcase

            "6": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10000;
                3'd2: font_row=5'b10000;
                3'd3: font_row=5'b11110;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b01110;
            endcase

            "7": case (row_bit)
                3'd0: font_row=5'b11111;
                3'd1: font_row=5'b00001;
                3'd2: font_row=5'b00010;
                3'd3: font_row=5'b00100;
                3'd4: font_row=5'b01000;
                3'd5: font_row=5'b01000;
                3'd6: font_row=5'b01000;
            endcase

            "8": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b01110;
                3'd4: font_row=5'b10001;
                3'd5: font_row=5'b10001;
                3'd6: font_row=5'b01110;
            endcase

            "9": case (row_bit)
                3'd0: font_row=5'b01110;
                3'd1: font_row=5'b10001;
                3'd2: font_row=5'b10001;
                3'd3: font_row=5'b01111;
                3'd4: font_row=5'b00001;
                3'd5: font_row=5'b00001;
                3'd6: font_row=5'b01110;
            endcase

            "C": case (row_bit)
                3'd0: font_row=5'b01111;
                3'd1: font_row=5'b10000;
                3'd2: font_row=5'b10000;
                3'd3: font_row=5'b10000;
                3'd4: font_row=5'b10000;
                3'd5: font_row=5'b10000;
                3'd6: font_row=5'b01111;
            endcase

            default: font_row = 5'b00000;

        endcase
    end

endmodule