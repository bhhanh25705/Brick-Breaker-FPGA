`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 05:00:07 PM
// Design Name: 
// Module Name: tb_brick_breaker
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

module tb_brick_breaker;

    reg clk = 0;
    always #5 clk = ~clk;            // Clock 100 MHz

    reg game_clk = 0;
    always #20 game_clk = ~game_clk; // Clock 25 MHz

    reg game_done = 0;
    reg vga_done = 0;

    wire top_done;
    wire [31:0] top_errors;

    integer errors = 0;
    integer vga_errors = 0;

    tb_top_25mhz_v3 top_test (
        .done(top_done),
        .failures(top_errors)
    );

    // Tin hieu game
    reg reset = 0;
    reg vsync = 1;
    reg right = 0;
    reg left = 0;
    reg press = 0;
    reg bonus = 0;

    wire [15:0] score, high_score, coin;
    wire [2:0] state, lives;
    wire [3:0] level;
    wire [1:0] cursor, bc, bg, pc;

    wire preview, owned;
    wire [15:0] price_bcd;
    wire [1:0] preview_idx;

    wire [9:0] px, bx, by, sx, sy;
    wire [7:0] pw;
    wire [47:0] grid;
    wire broken;

    game_logic dut (
        .clk_100mhz(game_clk),
        .reset(reset),
        .vsync(vsync),
        .move_right(right),
        .move_left(left),
        .pause_pulse(press),

        .effect_extra_life(1'b0),
        .effect_expand_paddle(1'b0),
        .effect_bonus_score(bonus),

        .brick_broken_pulse(broken),
        .spawn_x(sx),
        .spawn_y(sy),

        .paddle_x(px),
        .paddle_w(pw),
        .ball_x(bx),
        .ball_y(by),
        .brick_grid(grid),

        .lives(lives),
        .level(level),
        .score_bcd(score),
        .high_score_bcd(high_score),
        .coin_bcd(coin),

        .game_state(state),
        .shop_cursor(cursor),
        .shop_preview(preview),
        .shop_preview_idx(preview_idx),
        .shop_preview_owned(owned),
        .shop_price_bcd(price_bcd),
        .ball_color_sel(bc),
        .bg_color_sel(bg),
        .paddle_color_sel(pc)
    );

    // Khoi hien thi

    reg [9:0] x = 0;
    reg [9:0] y = 0;

    wire [3:0] r, g, b;

    video_renderer display_dut (
        .video_on(1'b1),
        .x(x),
        .y(y),

        .paddle_x(px),
        .paddle_w(pw),
        .ball_x(bx),
        .ball_y(by),
        .brick_grid(grid),

        .lives(lives),
        .level(level),
        .score_bcd(score),
        .high_score_bcd(high_score),
        .coin_bcd(coin),

        .game_state(state),
        .shop_cursor(cursor),
        .shop_preview(preview),
        .shop_preview_idx(preview_idx),
        .shop_preview_owned(owned),
        .shop_price_bcd(price_bcd),
        .ball_color_sel(bc),
        .bg_color_sel(bg),
        .paddle_color_sel(pc),

        .pu_active(1'b0),
        .pu_x(10'd0),
        .pu_y(10'd0),
        .pu_type(2'd0),

        .VGA_R(r),
        .VGA_G(g),
        .VGA_B(b)
    );

    // Khoi chia clock va dieu khien VGA

    reg vga_reset = 0;

    wire pix, hs, vs, active;
    wire [9:0] vga_x, vga_y;

    clk_div_25mhz div (
        .clk_100mhz(clk),
        .clk_25mhz(pix)
    );

    vga_controller vga (
        .clk_25mhz(pix),
        .reset(vga_reset),
        .hsync(hs),
        .vsync(vs),
        .video_on(active),
        .x(vga_x),
        .y(vga_y)
    );

    integer i, j, expect_int;

    integer ball_price;
    integer bg_price;
    integer pad_price;
    integer wallet_after_shop;

    integer clock_edges = 0;

    integer vi;
    integer hlow = 0;
    integer vlow = 0;
    integer visible = 0;

    time last_edge;
    reg [15:0] v;

    always @(posedge game_clk)
        clock_edges = clock_edges + 1;

    function [15:0] bcd;
        input integer n;
        begin
            bcd[15:12] = (n / 1000) % 10;
            bcd[11:8]  = (n / 100) % 10;
            bcd[7:4]   = (n / 10) % 10;
            bcd[3:0]   = n % 10;
        end
    endfunction

    function integer bcd_to_int;
        input [15:0] d;
        begin
            bcd_to_int =
                1000*d[15:12] +
                100*d[11:8] +
                10*d[7:4] +
                d[3:0];
        end
    endfunction

    task check;
        input ok;
        input [8*100-1:0] msg;

        begin
            if (ok !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL: %0s", msg);
            end else begin
                $display("PASS: %0s", msg);
            end
        end
    endtask

    task shop_keys;
        input [2:0] keys;

        begin
            @(negedge game_clk);

            {press, left, right} = keys;

            @(negedge game_clk);

            {press, left, right} = 3'b000;

            @(negedge game_clk);

            #1;
        end
    endtask

    function [11:0] expected_rgb;
        input [1:0] cat;
        input [1:0] idx;

        begin
            case (cat)
                // Mau bong
                2'd0: case (idx)
                    2'd0: expected_rgb = 12'hFFF;
                    2'd1: expected_rgb = 12'h238;
                    2'd2: expected_rgb = 12'hA64;
                    2'd3: expected_rgb = 12'hF6C;
                endcase

                // Mau nen
                2'd1: case (idx)
                    2'd0: expected_rgb = 12'h124;
                    2'd1: expected_rgb = 12'h314;
                    2'd2: expected_rgb = 12'h8AC;
                    2'd3: expected_rgb = 12'hCB8;
                endcase

                // Mau thanh do
                2'd2: case (idx)
                    2'd0: expected_rgb = 12'h58B;
                    2'd1: expected_rgb = 12'hFD0;
                    2'd2: expected_rgb = 12'hA33;
                    2'd3: expected_rgb = 12'h276;
                endcase

                default: expected_rgb = 12'h000;
            endcase
        end
    endfunction

    task check_name;
        input [79:0] name;
        input integer length;
        input [9:0] row_y;

        integer n;

        begin

            for (n=0; n<length; n=n+1) begin

                x=184+18*n;
                y=row_y;

                #1;

                check(
                    display_dut.shop_ui_inst.ch ==
                    name[(length-1-n)*8 +: 8],
                    "Full category name character"
                );

            end
        end
    endtask

    task check_price;

        input [15:0] expected;
        input [9:0] row_y;
        input [11:0] expected_color;

        begin

            check(
                price_bcd==expected,
                "Selected category BCD price"
            );

            y=row_y;
            x=364;

            #1;

            if (expected[11:8]!=0) begin

                check(
                    display_dut.shop_ui_inst.ch ==
                    8'h30+expected[11:8],
                    "Price hundreds digit"
                );

                x=382;
                #1;

                check(
                    display_dut.shop_ui_inst.ch ==
                    8'h30+expected[7:4],
                    "Price tens digit"
                );

                x=400;
                #1;

                check(
                    display_dut.shop_ui_inst.ch ==
                    8'h30+expected[3:0],
                    "Price units digit"
                );

                x=421;

            end else begin

                check(
                    display_dut.shop_ui_inst.ch ==
                    8'h30+expected[7:4],
                    "Price tens digit"
                );

                x=382;
                #1;

                check(
                    display_dut.shop_ui_inst.ch ==
                    8'h30+expected[3:0],
                    "Price units digit"
                );

                x=403;

            end

            #1;

            check(
                display_dut.shop_ui_inst.ch=="C" &&
                {r,g,b}==expected_color,
                "Price C glyph and affordability color"
            );

        end
    endtask

    task browse_all;

        input [1:0] cat;

        reg [1:0] start_idx, expected_idx;
        reg [15:0] before_coin;
        reg [5:0] equipped;
        reg [11:0] ownership;

        integer n;

        begin

            start_idx = preview_idx;
            before_coin = coin;
            equipped = {bc,bg,pc};

            ownership = {
                dut.ball_owned,
                dut.bg_owned,
                dut.pad_owned
            };

            x = 480;
            y = 210 + 30*cat;

            #1;

            for (n=0; n<4; n=n+1) begin

                expected_idx = start_idx + n;

                check(
                    preview &&
                    cursor==cat &&
                    preview_idx==expected_idx &&
                    {r,g,b}==expected_rgb(cat,expected_idx) &&
                    coin==before_coin &&
                    {bc,bg,pc}==equipped &&
                    {dut.ball_owned,dut.bg_owned,dut.pad_owned}==ownership,
                    "Browse: correct RGB, no spending, equip or ownership change"
                );

                shop_keys(3'b001);

            end

            check(
                preview_idx==start_idx,
                "Browse wraps through all four colors"
            );

            shop_keys(3'b010);

            check(
                preview_idx==(start_idx-2'd1),
                "Left preview wrap"
            );

            shop_keys(3'b001);

            check(
                preview_idx==start_idx,
                "Right preview restores start index"
            );

        end
    endtask

    initial begin

        $display("START GAME/COIN TESTS AT 25 MHz");
        // TC01: Kiem tra reset
        #8 reset = 1;
        #120 reset = 0;
        #40;

        check(
            clock_edges >= 4,
            "25 MHz game simulation clock running"
        );

        check(
            coin == 0 &&
            score == 0 &&
            lives == 3 &&
            state == 0 &&
            !preview &&
            dut.ball_owned == 4'b0001 &&
            dut.bg_owned == 4'b0001 &&
            dut.pad_owned == 4'b0001,
            "reset defaults and default color ownership"
        );

        ball_price=bcd_to_int(dut.BALL_PRICE_BCD);
        bg_price=bcd_to_int(dut.BG_PRICE_BCD);
        pad_price=bcd_to_int(dut.PAD_PRICE_BCD);

        wallet_after_shop=4000-ball_price-bg_price-pad_price;

        check(
            ball_price>=10 &&
            ball_price<=990 &&
            ball_price%10==0 &&

            bg_price>=10 &&
            bg_price<=990 &&
            bg_price%10==0 &&

            pad_price>=10 &&
            pad_price<=990 &&
            pad_price%10==0,

            "Configured prices are multiples of ten in 10..990"
        );
        // TC02: Kiem tra phep tinh BCD
        for (i = 0; i <= 9990; i = i + 10) begin

            v = bcd(i);

            expect_int = (i < ball_price) ? i : i-ball_price;

            if (dut.sub_coin_bcd(v,dut.BALL_PRICE_BCD)
                !== bcd(expect_int)) begin

                errors = errors + 1;
                $display("FAIL BALL borrow %d", i);
            end

            expect_int = (i < bg_price) ? i : i-bg_price;

            if (dut.sub_coin_bcd(v,dut.BG_PRICE_BCD)
                !== bcd(expect_int)) begin

                errors = errors + 1;
                $display("FAIL BG borrow %d", i);
            end

            expect_int = (i < pad_price) ? i : i-pad_price;

            if (dut.sub_coin_bcd(v,dut.PAD_PRICE_BCD)
                !== bcd(expect_int)) begin

                errors = errors + 1;
                $display("FAIL PAD borrow %d", i);
            end

            for (j = 0; j <= 15; j = j + 1) begin

                expect_int = i + j * 10;

                if (expect_int > 9990)
                    expect_int = 9990;

                if (dut.add_score_tens(v, j[3:0])
                    !== bcd(expect_int)) begin

                    errors = errors + 1;
                    $display("FAIL add %d %d", i, j);
                end

            end
        end

        check(
            errors == 0,
            "BCD exhaustive: 1000 balances x 3 prices, 16000 additions"
        );
        // TC03: Bat dau choi
        #40 press = 1;
        #40 press = 0;
        #40;

        check(
            state == 1,
            "start"
        );
        // TC04: Va cham lan dau voi gach cung
        #40 dut.brick_grid = 48'h000000000048;

        #40;

        dut.ball_x = 10'd180;
        dut.ball_y = 10'd104;

        dut.vx = 5'sd1;
        dut.vy = -5'sd2;

        #40 vsync = 0;
        #200;

        #40 vsync = 1;
        #200;

        check(
            score == 16'h0010 &&
            coin == 0 &&
            grid[3:2] == 2'b01,
            "hard brick first hit: score only"
        );

        // TC05: Pha gach cung

        #40;

        dut.ball_x = 10'd180;
        dut.ball_y = 10'd104;

        dut.vx = 5'sd1;
        dut.vy = -5'sd2;

        #40 vsync = 0;
        #200;

        #40 vsync = 1;
        #200;

        check(
            score == 16'h0020 &&
            coin == 16'h0010 &&
            grid[3:2] == 0,
            "hard brick destroyed: coin +10"
        );


        @(negedge game_clk);

        dut.coin_bcd = bcd(ball_price-10);

        shop_keys(3'b100); // Tam dung
        shop_keys(3'b011); // Mo cua hang

        check(
            state==5 &&
            cursor==0 &&
            !preview,
            "enter shop from pause"
        );

        check_name("BALL",4,200);
        check_name("BACKGROUND",10,230);
        check_name("PADDLE",6,260);

        x=364;
        y=200;

        #1;

        check(
            display_dut.shop_ui_inst.ch==" ",
            "menu shows SEL"
        );

        shop_keys(3'b100);

        check(
            preview &&
            preview_idx==0 &&
            owned &&
            coin==bcd(ball_price-10),
            "enter BALL preview at equipped default without spending"
        );

        x=364;
        y=200;

        #1;

        check(
            display_dut.shop_ui_inst.ch=="O",
            "equipped color shows ON"
        );

        browse_all(2'd0);

        shop_keys(3'b001);

        check(
            preview_idx==1 &&
            !owned &&
            bc==0,
            "locked BALL preview"
        );

        check_price(
            dut.BALL_PRICE_BCD,
            200,
            12'hF44
        );

        shop_keys(3'b100);

        check(
            preview &&
            coin==bcd(ball_price-10) &&
            bc==0 &&
            dut.ball_owned==4'b0001,
            "reject insufficient funds and remain in preview"
        );

        shop_keys(3'b011);

        check(
            state==5 &&
            !preview &&
            coin==bcd(ball_price-10) &&
            bc==0,
            "cancel preview free, return to menu"
        );

        shop_keys(3'b100);
        shop_keys(3'b001);

        @(negedge game_clk);

        dut.coin_bcd = dut.BALL_PRICE_BCD;

        #1;

        check_price(
            dut.BALL_PRICE_BCD,
            200,
            12'h3F3
        );

        shop_keys(3'b100);

        check(
            !preview &&
            coin==0 &&
            bc==1 &&
            dut.ball_owned==4'b0011,
            "exact configured price purchase unlocks and equips BALL"
        );

        shop_keys(3'b100);
        shop_keys(3'b010);

        check(
            owned &&
            preview_idx==0,
            "default BALL is already owned"
        );

        shop_keys(3'b100);

        check(
            coin==0 &&
            bc==0 &&
            !preview,
            "equip default free"
        );

        shop_keys(3'b100);
        shop_keys(3'b001);

        x=364;
        y=200;

        #1;

        check(
            owned &&
            {r,g,b}==12'h3F3 &&
            display_dut.shop_ui_inst.ch=="U",
            "owned color shows green USE"
        );

        shop_keys(3'b100);

        check(
            coin==0 &&
            bc==1 &&
            !preview,
            "re-equip purchased BALL free"
        );

        @(negedge game_clk);

        dut.coin_bcd = 16'h1000;

        shop_keys(3'b100);
        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            coin==bcd(1000-ball_price) &&
            bc==2 &&
            dut.ball_owned==4'b0111,
            "subtract configured price from 1000"
        );

        @(negedge game_clk);

        dut.coin_bcd = 16'h4000;

        shop_keys(3'b100);
        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            coin==bcd(4000-ball_price) &&
            bc==3 &&
            dut.ball_owned==4'b1111,
            "subtract configured price from 4000; all BALL colors owned"
        );

        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            cursor==1 &&
            owned &&
            preview_idx==0,
            "BG default owned"
        );

        browse_all(2'd1);

        shop_keys(3'b001);

        check(
            !owned &&
            dut.bg_owned==4'b0001,
            "BG ownership independent of BALL"
        );

        check_price(
            dut.BG_PRICE_BCD,
            230,
            12'h3F3
        );

        shop_keys(3'b100);

        check(
            bg==1 &&
            coin==bcd(4000-ball_price-bg_price) &&
            dut.bg_owned==4'b0011,
            "buy background"
        );

        shop_keys(3'b100);
        shop_keys(3'b010);
        shop_keys(3'b100);

        shop_keys(3'b100);
        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            bg==1 &&
            coin==bcd(4000-ball_price-bg_price),
            "re-equip background free"
        );

        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            cursor==2 &&
            owned &&
            preview_idx==0,
            "PAD default owned"
        );

        browse_all(2'd2);

        shop_keys(3'b001);

        check(
            !owned &&
            dut.pad_owned==4'b0001,
            "PAD ownership independent of BALL/BG"
        );

        check_price(
            dut.PAD_PRICE_BCD,
            260,
            12'h3F3
        );

        shop_keys(3'b100);

        check(
            pc==1 &&
            coin==bcd(wallet_after_shop) &&
            dut.pad_owned==4'b0011,
            "buy paddle"
        );

        shop_keys(3'b100);
        shop_keys(3'b010);
        shop_keys(3'b100);

        shop_keys(3'b100);
        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            pc==1 &&
            coin==bcd(wallet_after_shop),
            "re-equip paddle free"
        );

        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            state==2 &&
            coin==bcd(wallet_after_shop) &&
            !preview,
            "exit shop free"
        );

        x = 398;
        y = 8;

        #40;

        check(
            {r,g,b} == 12'h3F3,
            "coin HUD green"
        );

        #40 press = 1;
        #40 press = 0;
        #40;

        #40 bonus = 1;
        #40 bonus = 0;
        #40;

        check(
            coin == bcd(wallet_after_shop+50) &&
            score == 16'h0070,
            "bonus +50 to both"
        );

        #40 dut.brick_grid = 48'h000000000004;

        #40;

        dut.ball_x = 10'd180;
        dut.ball_y = 10'd104;

        dut.vx = 5'sd1;
        dut.vy = -5'sd2;

        #40 vsync = 0;
        #200;

        #40 vsync = 1;
        #200;

        check(
            state == 6 &&
            coin == bcd(wallet_after_shop+60) &&
            score == 16'h0080,
            "last brick: level complete"
        );

        #40 press = 1;
        #40 press = 0;
        #40;

        check(
            state == 0 &&
            level == 2 &&
            lives == 3 &&
            coin == bcd(wallet_after_shop+60) &&
            score == 16'h0080,
            "next level retains score, coin and lives"
        );

        #40 dut.game_state = 3'd3;

        #40;

        #40 press = 1;
        #40 press = 0;
        #40;

        check(
            state == 0 &&
            level == 1 &&
            lives == 3 &&
            score == 0 &&
            coin == bcd(wallet_after_shop+60) &&
            high_score == 16'h0080 &&
            bc == 3 &&
            bg == 1 &&
            pc == 1 &&
            dut.ball_owned==4'b1111 &&
            dut.bg_owned==4'b0011 &&
            dut.pad_owned==4'b0011,
            "restart retains wallet, high score, colors and ownership"
        );

        #40 dut.game_state = 3'd4;

        #40;

        #40 press = 1;
        #40 press = 0;
        #40;

        check(
            state == 0 &&
            coin == bcd(wallet_after_shop+60) &&
            bc == 3 &&
            dut.ball_owned==4'b1111 &&
            dut.bg_owned==4'b0011 &&
            dut.pad_owned==4'b0011,
            "win restart retains wallet and ownership"
        );

        #40 reset = 1;
        #40;

        check(
            coin == 0 &&
            high_score == 0 &&
            bc == 0 &&
            bg == 0 &&
            pc == 0 &&
            !preview &&
            dut.ball_owned==4'b0001 &&
            dut.bg_owned==4'b0001 &&
            dut.pad_owned==4'b0001,
            "hard reset clears purchases and restores free defaults"
        );

        @(negedge game_clk);

        reset=0;

        @(negedge game_clk);

        dut.coin_bcd=bcd(3*(bg_price+pad_price));
        dut.level=4'd3;

        shop_keys(3'b011);

        check(
            state==5 &&
            cursor==0,
            "enter Shop from IDLE"
        );

        shop_keys(3'b001);
        shop_keys(3'b100);

        browse_all(2'd1);

        for (i=1; i<=3; i=i+1) begin

            if (i!=1)
                shop_keys(3'b100);

            shop_keys(3'b001);
            shop_keys(3'b100);

            check(
                bg==i &&
                coin==bcd(3*(bg_price+pad_price)-i*bg_price),
                "buy each new BG color once"
            );

        end

        shop_keys(3'b001);
        shop_keys(3'b100);

        for (i=1; i<=3; i=i+1) begin

            if (i!=1)
                shop_keys(3'b100);

            shop_keys(3'b001);
            shop_keys(3'b100);

            check(
                pc==i &&
                coin==bcd(3*pad_price-i*pad_price),
                "buy each new PAD color once"
            );

        end

        check(
            dut.ball_owned==4'b0001 &&
            dut.bg_owned==4'b1111 &&
            dut.pad_owned==4'b1111 &&
            coin==0,
            "independent full BG/PAD ownership"
        );

        shop_keys(3'b100);
        shop_keys(3'b001);
        shop_keys(3'b100);

        check(
            pc==0 &&
            coin==0,
            "PAD wrap to default without spending"
        );

        shop_keys(3'b100);
        shop_keys(3'b010);
        shop_keys(3'b100);

        check(
            pc==3 &&
            coin==0,
            "PAD owned color with zero wallet"
        );

        shop_keys(3'b011);

        check(
            state==0 &&
            !preview &&
            coin==0,
            "combo exits menu to IDLE"
        );

        if (errors == 0)
            $display("ALL GAME/COIN/SHOP TESTS PASSED");
        else
            $display("GAME/COIN FAILURES: %0d", errors);

        game_done = 1;

    end

    initial begin

        $display("START VGA/CLOCK TESTS");

        #1 vga_reset = 1;

        repeat (3)
            @(negedge pix);

        vga_reset = 0;

        for (vi = 0; vi < 420000; vi = vi + 1) begin

            @(posedge pix);

            #1;

            if (vi > 0 && ($time - last_edge) != 40)
                vga_errors = vga_errors + 1;

            last_edge = $time;

            if (vga_x !== (vi % 800) ||
                vga_y !== (vi / 800))

                vga_errors = vga_errors + 1;

            if (hs !== !((vga_x >= 656) &&
                         (vga_x < 752)))

                vga_errors = vga_errors + 1;

            if (vs !== !((vga_y >= 490) &&
                         (vga_y < 492)))

                vga_errors = vga_errors + 1;

            if (active !== ((vga_x < 640) &&
                            (vga_y < 480)))

                vga_errors = vga_errors + 1;

            if (!hs)
                hlow = hlow + 1;

            if (!vs)
                vlow = vlow + 1;

            if (active)
                visible = visible + 1;

        end

        if (hlow != 50400 ||
            vlow != 1600 ||
            visible != 307200)

            vga_errors = vga_errors + 1;

        $display("--------------------------------");
        $display("Total pixels   : %0d", vi);
        $display("Visible pixels : %0d", visible);
        $display("HSYNC low      : %0d", hlow);
        $display("VSYNC low      : %0d", vlow);

        if (vga_errors == 0)
            $display("ALL VGA/CLOCK TESTS PASSED");
        else
            $display("VGA/CLOCK FAILURES: %0d", vga_errors);

        vga_done = 1;

    end

    initial begin

        wait (game_done && vga_done && top_done);

        $display("================================");
        $display("BRICK BREAKER SHOP FINAL TEST SUMMARY");
        $display("================================");

        $display("Game/Coin/Shop errors : %0d", errors);
        $display("VGA/Clock errors      : %0d", vga_errors);
        $display("Top/Input/LFSR errors : %0d", top_errors);

        if (errors == 0 &&
            vga_errors == 0 &&
            top_errors == 0)

            $display("ALL BRICK BREAKER TESTS PASSED");

        else

            $display(
                "TOTAL FAILURES: %0d",
                errors + vga_errors + top_errors
            );

        $timeformat(-3, 6, " ms", 16);

        $display("Simulation time: %0t", $time);

        $display("================================");

        $finish;

    end

    initial begin

        #100000;

        if (!game_done) begin
            $display("FAIL: GAME TEST TIMEOUT");
            $finish;
        end

    end

    initial begin

        #160000000;

        $display("FAIL: GLOBAL TIMEOUT (160 ms)");

        $finish;

    end

endmodule


module tb_top_25mhz_v3 (
    output reg done,
    output reg [31:0] failures
);

    reg clk = 0;
    always #5 clk = ~clk;

    reg reset = 0;

    reg btn_right = 0;
    reg btn_left  = 0;
    reg btn_pause = 0;

    wire [2:0] led;

    wire hs, vs;
    wire [3:0] r, g, b;

    integer pause_count = 0;
    integer old_paddle;

    // 1. Khoi top cua he thong

    brick_breaker_top dut (
        .clk_100mhz(clk),
        .reset(reset),

        .btn_right(btn_right),
        .btn_left(btn_left),
        .btn_pause(btn_pause),

        .led(led),

        .VGA_HS(hs),
        .VGA_VS(vs),
        .VGA_R(r),
        .VGA_G(g),
        .VGA_B(b)
    );

    always @(posedge dut.clk_25mhz) begin

        if (!dut.reset_25 && dut.pause_pulse)
            pause_count = pause_count + 1;

    end

    task check_top;

        input ok;
        input [8*100-1:0] msg;

        begin

            if (ok !== 1'b1) begin

                failures = failures + 1;
                $display("FAIL: %0s", msg);

            end else begin

                $display("PASS: %0s", msg);

            end

        end
    endtask

    // Cho den lan cap nhat khung hinh tiep theo

    task wait_frame;

        begin

            @(negedge dut.clk_25mhz);

            while (dut.logic_inst.frame_tick !== 1'b1)
                @(negedge dut.clk_25mhz);

            @(posedge dut.clk_25mhz);

            #1;

        end
    endtask

    // 2. Kiem thu khoi vat pham

    reg pu_reset = 0;
    reg pu_vsync = 1;
    reg broken = 0;

    wire pu_active;
    wire [9:0] pu_x, pu_y;
    wire [1:0] pu_type;

    wire extra_life;
    wire expand_paddle;
    wire bonus_score;

    reg [15:0] old_lfsr;

    powerup_lfsr pu_test (
        .clk_100mhz(dut.clk_25mhz),
        .reset(pu_reset),
        .vsync(pu_vsync),

        .game_state(3'd1),
        .brick_broken_pulse(broken),

        .spawn_x(10'd280),
        .spawn_y(10'd376),

        .paddle_x(10'd280),
        .paddle_w(8'd80),

        .pu_active(pu_active),
        .pu_x(pu_x),
        .pu_y(pu_y),
        .pu_type(pu_type),

        .effect_extra_life(extra_life),
        .effect_expand_paddle(expand_paddle),
        .effect_bonus_score(bonus_score)
    );

    function [1:0] expected_type;

        input [15:0] value;

        begin

            case (value[5:4])
                2'b00: expected_type = 2'b01;
                2'b01: expected_type = 2'b10;
                default: expected_type = 2'b11;
            endcase

        end
    endfunction

    // 3. Kiem tra tung loai vat pham

    task test_item;

        input [1:0] item;
        integer attempts;

        begin

            @(negedge dut.clk_25mhz);

            attempts = 0;

            while (
                ((pu_test.lfsr[3:0] >= 4'd6) ||
                 (expected_type(pu_test.lfsr) != item))
                 && attempts < 1000
            ) begin

                @(negedge dut.clk_25mhz);

                attempts = attempts + 1;

            end

            check_top(
                attempts < 1000,
                "LFSR selects requested item type"
            );

            if (attempts < 1000) begin

                broken = 1;

                @(negedge dut.clk_25mhz);

                broken = 0;

                check_top(
                    pu_active &&
                    pu_type == item &&
                    pu_x == 10'd296 &&
                    pu_y == 10'd376,
                    "Power-up spawned correctly"
                );

                // Suon xuong cua VSYNC

                pu_vsync = 0;

                repeat (3)
                    @(negedge dut.clk_25mhz);

                check_top(
                    !pu_active,
                    "Power-up collected by paddle"
                );

                case (item)

                    2'b01:
                        check_top(
                            extra_life &&
                            !expand_paddle &&
                            !bonus_score,
                            "Extra life effect"
                        );

                    2'b10:
                        check_top(
                            !extra_life &&
                            expand_paddle &&
                            !bonus_score,
                            "Expand paddle effect"
                        );

                    2'b11:
                        check_top(
                            !extra_life &&
                            !expand_paddle &&
                            bonus_score,
                            "Bonus score effect"
                        );

                endcase

                pu_vsync = 1;

                @(negedge dut.clk_25mhz);

                check_top(
                    !extra_life &&
                    !expand_paddle &&
                    !bonus_score,
                    "Power-up effect is one clock pulse"
                );

                repeat (3)
                    @(negedge dut.clk_25mhz);

            end

        end
    endtask

    // 4. Kiem thu tich hop he thong

    initial begin

        done = 0;
        failures = 0;

        $display("START TOP/INPUT/LFSR TESTS");

        // TC01: Kiem tra reset

        #1;

        reset = 1;
        pu_reset = 1;

        #200;

        reset = 0;

        #200;

        check_top(
            dut.game_state == 3'd0 &&
            dut.lives == 3'd3 &&
            dut.score_bcd == 16'h0000 &&
            dut.coin_bcd == 16'h0000,
            "Top-level reset defaults"
        );

        // TC02: Loai bo xung nut nhan qua ngan

        btn_right = 1;

        #2000000;

        check_top(
            dut.move_right == 0,
            "Reject button pulse shorter than 10ms"
        );

        btn_right = 0;

        #1000000;

        check_top(
            dut.move_right == 0,
            "Short pulse did not change input state"
        );

        // TC03: Nhan nut nhan khi tin hieu on dinh

        btn_right = 1;
        btn_pause = 1;

        #9900000;

        check_top(
            dut.move_right == 0 &&
            pause_count == 0,
            "No button acceptance before 10ms"
        );

        #200000;

        check_top(
            dut.move_right == 1 &&
            led[0] == 1,
            "Right button accepted after 10ms"
        );

        check_top(
            dut.game_state == 3'd1,
            "Start game through actual BTN2"
        );

        check_top(
            pause_count == 1,
            "Start button generates one pulse"
        );

        // TC04: Di chuyen thanh do sang phai

        old_paddle = dut.paddle_x;

        wait_frame;

        check_top(
            dut.paddle_x == old_paddle + 6,
            "Paddle moves right 6 pixels per frame"
        );

        check_top(
            pause_count == 1,
            "Holding BTN2 does not repeat Start/Pause"
        );

        // TC05: Di chuyen thanh do sang trai

        btn_right = 0;
        btn_pause = 0;
        btn_left = 1;

        #10100000;

        check_top(
            dut.move_right == 0 &&
            dut.move_left == 1 &&
            led[1] == 1,
            "Release right and accept left button"
        );

        old_paddle = dut.paddle_x;

        wait_frame;

        check_top(
            dut.paddle_x == old_paddle - 6,
            "Paddle moves left 6 pixels per frame"
        );

        // TC06: Tam dung tro choi

        btn_left = 0;
        btn_pause = 1;

        #10100000;

        check_top(
            dut.game_state == 3'd2 &&
            led[2] == 1,
            "Pause game through actual BTN2"
        );

        check_top(
            pause_count == 2,
            "Second button press generates second pulse"
        );

        old_paddle = dut.paddle_x;

        wait_frame;

        check_top(
            dut.game_state == 3'd2 &&
            dut.paddle_x == old_paddle &&
            pause_count == 2,
            "Pause state remains stable across VGA frame"
        );

        // TC07: Reset toan bo he thong

        btn_pause = 0;

        reset = 1;

        #200;

        reset = 0;

        #200;

        check_top(
            dut.game_state == 3'd0 &&
            dut.lives == 3'd3 &&
            dut.score_bcd == 0 &&
            dut.coin_bcd == 0,
            "Top-level hard reset"
        );

        // TC08: Kiem tra gia tri khoi tao LFSR

        @(negedge dut.clk_25mhz);

        check_top(
            pu_test.lfsr == 16'hACE1,
            "LFSR reset seed ACE1"
        );

        pu_reset = 0;
        old_lfsr = pu_test.lfsr;

        @(negedge dut.clk_25mhz);

        // TC09: Kiem tra dich va phan hoi LFSR

        check_top(
            pu_test.lfsr ==
            {old_lfsr[14:0],
             old_lfsr[15] ^
             old_lfsr[13] ^
             old_lfsr[12] ^
             old_lfsr[10]},
            "LFSR feedback and shift operation"
        );

        // TC10: Vat pham tang mang

        test_item(2'b01);

        // TC11: Vat pham mo rong thanh do

        test_item(2'b10);

        // TC12: Vat pham cong diem

        test_item(2'b11);

        // Kiem tra Shop bang tin hieu nut nhan thuc te

        // Nhan BTN0 va BTN1 de mo cua hang

        btn_right=1;
        btn_left=1;

        #10100000;

        check_top(
            dut.game_state==5 &&
            !dut.shop_preview,
            "Top: both buttons open Shop"
        );

        btn_right=0;
        btn_left=0;

        #10100000;

        // Nhan BTN2 de xem truoc mau

        btn_pause=1;

        #10100000;

        check_top(
            dut.shop_preview &&
            dut.shop_preview_idx==0 &&
            dut.coin_bcd==0,
            "Top: BTN2 opens preview without spending"
        );

        // Giu BTN2 khong duoc xac nhan them lan nua

        #1000000;

        check_top(
            dut.shop_preview &&
            pause_count==3,
            "Top: holding BTN2 does not confirm repeatedly"
        );

        // Nhan BTN0 va BTN1 de huy xem truoc

        btn_pause=0;
        btn_right=1;
        btn_left=1;

        #10100000;

        check_top(
            dut.game_state==5 &&
            !dut.shop_preview &&
            dut.coin_bcd==0,
            "Top: both buttons cancel preview"
        );

        btn_right=0;
        btn_left=0;

        #10100000;

        // Nhan BTN0 va BTN1 de thoat cua hang

        btn_right=1;
        btn_left=1;

        #10100000;

        check_top(
            dut.game_state==0 &&
            dut.coin_bcd==0,
            "Top: both buttons exit menu to IDLE"
        );

        btn_right=0;
        btn_left=0;

        if (failures == 0)
            $display("ALL TOP/INPUT/LFSR TESTS PASSED");

        else

            $display(
                "TOP/INPUT/LFSR FAILURES: %0d",
                failures
            );

        done = 1;

    end

endmodule