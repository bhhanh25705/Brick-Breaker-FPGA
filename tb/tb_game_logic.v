`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 05:15:23 PM
// Design Name: 
// Module Name: tb_game_logic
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

`timescale 1ns / 1ps
// Testbench kiem thu khoi Game Logic

module tb_game_logic;
    reg clk=0, reset=0, vsync=1;
    reg right=0, left=0, press=0;
    reg extra=0, expand=0, bonus=0;
    always #20 clk=~clk;

    wire [9:0] px,bx,by,sx,sy;
    wire [7:0] pw;
    wire [47:0] grid;
    wire [2:0] lives,state;
    wire [3:0] level;
    wire [15:0] score,hi,coin,price;
    wire broken,preview,owned;
    wire [1:0] cursor,idx,bc,bg,pc;

    game_logic dut (
        .clk_100mhz(clk), .reset(reset), .vsync(vsync),
        .move_right(right), .move_left(left), .pause_pulse(press),
        .effect_extra_life(extra), .effect_expand_paddle(expand),
        .effect_bonus_score(bonus), .brick_broken_pulse(broken),
        .spawn_x(sx), .spawn_y(sy), .paddle_x(px), .paddle_w(pw),
        .ball_x(bx), .ball_y(by), .brick_grid(grid), .lives(lives),
        .level(level), .score_bcd(score), .high_score_bcd(hi),
        .coin_bcd(coin), .game_state(state), .shop_preview(preview),
        .shop_preview_idx(idx), .shop_preview_owned(owned),
        .shop_price_bcd(price), .shop_cursor(cursor),
        .ball_color_sel(bc), .bg_color_sel(bg), .paddle_color_sel(pc)
    );

    integer errors=0;
    integer ball_price,bg_price,pad_price;
    reg [15:0] saved_coin,saved_score,saved_hi;
    reg [2:0] saved_lives;
    reg [9:0] saved_bx,saved_by;

    task check;
        input ok;
        input [8*100-1:0] msg;
        begin
            if(ok === 1'b1) $display("PASS: %0s",msg);
            else begin errors=errors+1; $display("FAIL: %0s",msg); end
        end
    endtask

    function [15:0] bcd;
        input integer n;
        begin
            bcd[15:12]=(n/1000)%10; bcd[11:8]=(n/100)%10;
            bcd[7:4]=(n/10)%10; bcd[3:0]=n%10;
        end
    endfunction

    function integer decimal;
        input [15:0] a;
        begin
            decimal=1000*a[15:12]+100*a[11:8]+10*a[7:4]+a[3:0];
        end
    endfunction

    // Thu tu nut nhan {BTN2, BTN1, BTN0}, moi lan nhan deu co nha nut
    task keys;
        input [2:0] k;
        begin
            @(negedge clk);
            {press,left,right}=k;
            @(negedge clk);
            {press,left,right}=0;
            repeat(2) @(negedge clk);
        end
    endtask

    // Tao VSYNC gia lap de khong phai cho het khung hinh VGA
    task frame;
        begin
            repeat(4) @(negedge clk);
            vsync=0;
            repeat(3) @(negedge clk);
            vsync=1;
        end
    endtask

    task hit_brick;
        begin
            @(negedge clk);
            dut.ball_x=180; dut.ball_y=104;
            dut.vx=5'sd1; dut.vy=-5'sd2;
            frame;
        end
    endtask

    task effect;
        input [2:0] e;
        begin
            @(negedge clk);
            {extra,expand,bonus}=e;
            @(negedge clk);
            {extra,expand,bonus}=0;
        end
    endtask

    initial begin
        #1 reset=1;
        repeat(4) @(negedge clk);
        check(state==0 && lives==3 && level==1 && score==0 && coin==0 &&
              px==280 && pw==80 && bx==316 && by==380 &&
              dut.ball_owned==4'b0001 && dut.bg_owned==4'b0001 &&
              dut.pad_owned==4'b0001, "Reset defaults");
        reset=0;

        ball_price=decimal(dut.BALL_PRICE_BCD);
        bg_price=decimal(dut.BG_PRICE_BCD);
        pad_price=decimal(dut.PAD_PRICE_BCD);

        // TC01: Kiem tra chuyen dong va trang thai game
        right=1; frame;
        check(px==286 && bx==322,"IDLE: paddle right and ball follows");
        right=0; left=1; frame;
        check(px==280 && bx==316,"IDLE: paddle left");
        left=0;
        keys(3'b100);
        check(state==1,"IDLE -> PLAY");

        // TC02: Kiem tra va cham voi tuong va thanh do
        @(negedge clk);
        dut.ball_x=117; dut.ball_y=200; dut.vx=-5'sd2; dut.vy=5'sd2;
        frame;
        check(bx==116 && dut.vx==5'sd2,"Bounce on left wall");
        @(negedge clk);
        dut.ball_x=300; dut.ball_y=73; dut.vx=5'sd1; dut.vy=-5'sd2;
        frame;
        check(by==72 && dut.vy==5'sd2,"Bounce on top wall");
        @(negedge clk);
        dut.ball_x=312; dut.ball_y=379; dut.vx=5'sd1; dut.vy=5'sd2;
        frame;
        check(by==380 && dut.vy<0,"Bounce on paddle");

        // TC03: Kiem tra pha gach cung, sau do pha gach thuong con lai
        @(negedge clk);
        // Vi tri 1 la gach cung, vi tri 3 la gach thuong
        dut.brick_grid=48'h000000000048;
        hit_brick;
        check(grid[3:2]==2'b01 && score==16'h0010 &&
              coin==0 && !broken, "Hard brick first hit: score only");
        hit_brick;
        check(grid[3:2]==2'b00 && score==16'h0020 &&
              coin==16'h0010 && broken && sx==178 && sy==88,
              "Hard brick destroyed: coin and spawn pulse");
        @(negedge clk);
        check(!broken,"Brick broken pulse lasts one clock");

        // TC04: Kiem tra hieu ung vat pham va tam dung
        effect(3'b001);
        check(score==16'h0070 && coin==16'h0060,"Bonus adds 50 to both");
        effect(3'b100);
        check(lives==4,"Extra life");
        effect(3'b100); effect(3'b100);
        check(lives==5,"Extra life capped at 5");
        effect(3'b010);
        check(pw==120 && dut.expand_timer==600,"Paddle expansion");
        @(negedge clk);
        dut.expand_timer=1;
        frame;
        check(pw==80 && dut.expand_timer==0,"Expansion timer expires");
        keys(3'b100);
        check(state==2,"PLAY -> PAUSE");
        saved_bx=bx; saved_by=by;
        frame;
        check(bx==saved_bx && by==saved_by,"Pause freezes ball");

        // TC05: Xem truoc mau, tu choi mua, mua va trang bi mien phi
        keys(3'b011);
        check(state==5 && cursor==0 && !preview,"Open shop from PAUSE");
        check(price==dut.BALL_PRICE_BCD,"BALL price");
        @(negedge clk); dut.coin_bcd=bcd(ball_price-10);
        keys(3'b100);
        check(preview && idx==0 && owned,"Default BALL preview owned");
        keys(3'b010);
        check(idx==3,"Preview wraps left: 0 -> 3");
        keys(3'b001);
        check(idx==0,"Preview wraps right: 3 -> 0");
        keys(3'b001);
        check(idx==1 && !owned && bc==0 &&
              coin==bcd(ball_price-10),"Browse without purchase");
        keys(3'b100);
        check(preview && !owned && bc==0 &&
              coin==bcd(ball_price-10),"Reject insufficient wallet");
        @(negedge clk); dut.coin_bcd=bcd(ball_price);
        keys(3'b100);
        check(!preview && coin==0 && bc==1 && dut.ball_owned==4'b0011,
              "Buy BALL at exact price");
        keys(3'b100); keys(3'b010); keys(3'b100);
        check(!preview && coin==0 && bc==0,"Equip default for free");
        keys(3'b100); keys(3'b001); keys(3'b100);
        check(!preview && coin==0 && bc==1,"Re-equip purchased BALL free");

        // TC06: Kiem tra mua mau nen va thanh do doc lap
        @(negedge clk); dut.coin_bcd=bcd(4000);
        keys(3'b001);
        check(cursor==1 && price==dut.BG_PRICE_BCD,"BACKGROUND price");
        keys(3'b100); keys(3'b001); keys(3'b100);
        check(!preview && bg==1 && dut.bg_owned==4'b0011 &&
              dut.pad_owned==4'b0001 && coin==bcd(4000-bg_price),
              "Buy BACKGROUND independently");

        keys(3'b001);
        check(cursor==2 && price==dut.PAD_PRICE_BCD,"PADDLE price");
        keys(3'b100); keys(3'b001); keys(3'b100);
        check(!preview && pc==1 && dut.pad_owned==4'b0011 &&
              coin==bcd(4000-bg_price-pad_price),"Buy PADDLE");
        saved_coin=coin;
        keys(3'b100); keys(3'b001); keys(3'b011);
        check(!preview && pc==1 && coin==saved_coin,"Cancel preview free");
        keys(3'b001);
        check(cursor==3,"Select EXIT");
        keys(3'b100);
        check(state==2 && coin==saved_coin,"EXIT returns to PAUSE");
        keys(3'b100);
        check(state==1,"Resume PLAY");

        // TC07: Hoan thanh cap do, luu so coin sau khi nhan thuong neu co
        @(negedge clk); dut.brick_grid=48'h000000000004;
        hit_brick;
        check(state==6 && level==1 && grid==0,"Last brick completes level");
        saved_coin=coin; saved_score=score; saved_lives=lives;
        keys(3'b100);
        check(state==0 && level==2 && coin==saved_coin &&
              score==saved_score && lives==saved_lives &&
              bc==1 && bg==1 && pc==1 &&
              dut.ball_owned==4'b0011 && dut.bg_owned==4'b0011 &&
              dut.pad_owned==4'b0011,"Next level retains data and colors");

        // TC08: Het mang, choi lai va chien thang o cap 3
        keys(3'b100);
        @(negedge clk);
        dut.lives=1; dut.ball_x=180; dut.ball_y=410;
        dut.vx=5'sd1; dut.vy=5'sd2;
        frame;
        check(state==3 && lives==0,"Lava: GAME OVER");
        saved_coin=coin; saved_hi=hi;
        keys(3'b100);
        check(state==0 && level==1 && lives==3 && score==0 &&
              coin==saved_coin && hi==saved_hi &&
              bc==1 && bg==1 && pc==1 &&
              dut.ball_owned==4'b0011 && dut.bg_owned==4'b0011 &&
              dut.pad_owned==4'b0011,"Restart retains wallet and ownership");

        keys(3'b100);
        @(negedge clk);
        dut.level=3; dut.brick_grid=48'h000000000004;
        hit_brick;
        check(state==4,"Last brick at level 3: WIN");

        // TC09: Reset toan bo va xoa du lieu luu trong phien choi
        @(negedge clk); reset=1;
        @(negedge clk);
        check(state==0 && level==1 && lives==3 && score==0 &&
              coin==0 && hi==0 && bc==0 && bg==0 && pc==0 &&
              dut.ball_owned==4'b0001 && dut.bg_owned==4'b0001 &&
              dut.pad_owned==4'b0001,"Hard reset restores free defaults");
        $display("GAME LOGIC errors: %0d",errors);
        if(errors==0) $display("ALL GAME LOGIC TESTS PASSED");
        else $display("GAME LOGIC TEST FAILED");
        $finish;
    end
    initial begin #10000000; $display("FAIL: timeout"); $finish; end
endmodule
