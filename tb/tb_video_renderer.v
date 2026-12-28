`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 05:45:27 PM
// Design Name: 
// Module Name: tb_video_renderer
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

module tb_video_renderer;
    reg video_on=1;
    reg [9:0] x=0,y=0;
    reg [9:0] px=280,bx=316,by=350;
    reg [7:0] pw=80;
    reg [47:0] grid=48'h000000000039; // Gach thuong, gach cung, gach xi mang
    reg [2:0] lives=3, state=1;
    reg [3:0] level=1;
    reg [15:0] score=16'h8234, hi=16'h8000, coin=16'h0020;
    reg [1:0] cursor=0, idx=0, bc=0, bg=0, pc=0;
    reg preview=0, owned=1;
    reg [15:0] price=16'h0030;
    reg pu_active=0;
    reg [9:0] pu_x=400,pu_y=300;
    reg [1:0] pu_type=1;
    wire [3:0] r,g,b;
    wire [11:0] rgb={r,g,b};

    video_renderer dut (
        .video_on(video_on), .x(x), .y(y),
        .paddle_x(px), .paddle_w(pw), .ball_x(bx), .ball_y(by),
        .brick_grid(grid), .lives(lives), .level(level),
        .score_bcd(score), .high_score_bcd(hi), .coin_bcd(coin),
        .game_state(state), .shop_cursor(cursor), .shop_preview(preview),
        .shop_preview_idx(idx), .shop_preview_owned(owned),
        .shop_price_bcd(price), .ball_color_sel(bc), .bg_color_sel(bg),
        .paddle_color_sel(pc), .pu_active(pu_active), .pu_x(pu_x),
        .pu_y(pu_y), .pu_type(pu_type), .VGA_R(r), .VGA_G(g), .VGA_B(b)
    );

    integer errors=0,i,j;
    reg [11:0] ball_colors[0:3],bg_colors[0:3],pad_colors[0:3];

    task check;
        input ok;
        input [8*90-1:0] msg;
        begin
            if(ok === 1'b1) $display("PASS: %0s",msg);
            else begin errors=errors+1; $display("FAIL: %0s",msg); end
        end
    endtask

    task pixel;
        input [9:0] xx,yy;
        input [11:0] expected;
        input [8*90-1:0] msg;
        begin
            x=xx; y=yy; #10;
            check(rgb===expected,msg);
            if(rgb!==expected)
                $display("  x=%0d y=%0d expected=%h got=%h",x,y,expected,rgb);
        end
    endtask

    task character;
        input integer row_y,char_index;
        input [7:0] expected;
        begin
            x=148+18*char_index; y=row_y; #10;
            check(dut.shop_ui_inst.ch===expected,"Shop character");
            if(dut.shop_ui_inst.ch!==expected)
                $display("  y=%0d idx=%0d expected=%c got=%c",
                         row_y,char_index,expected,dut.shop_ui_inst.ch);
        end
    endtask

    initial begin
        // Bang mau tham chieu cua video_renderer
        // Cap nhat cac gia tri nay neu thay doi bang mau
        ball_colors[0]=12'hFFF; ball_colors[1]=12'h238;
        ball_colors[2]=12'hA64; ball_colors[3]=12'hF6C;
        bg_colors[0]=12'h124; bg_colors[1]=12'h314;
        bg_colors[2]=12'h8AC; bg_colors[3]=12'hCB8;
        pad_colors[0]=12'h58B; pad_colors[1]=12'hFD0;
        pad_colors[2]=12'hA33; pad_colors[3]=12'h276;

        // TC01: Kiem tra mau cac diem anh trong san choi
        #10;
        pixel(320,354,ball_colors[0],"Ball");
        pixel(300,390,pad_colors[0],"Paddle");
        pixel(250,300,bg_colors[0],"Background");
        pixel(105,100,12'hAAA,"Wall");
        pixel(135,90,12'hF22,"Normal brick");
        pixel(180,90,12'hFD0,"Hard brick");
        pixel(230,90,12'h777,"Cement brick");
        pixel(250,420,12'hF30,"Lava");
        pixel(20,100,12'h112,"Outer area");
        video_on=0;
        pixel(320,354,12'h000,"VGA blanking");
        video_on=1;

        // TC02: Kiem tra HUD va vat pham
        pixel(20,8,12'hFFF,"Score digit");
        pixel(150,8,12'hFD0,"High score digit");
        pixel(386,8,12'h3F3,"Coin digit");
        pixel(501,13,12'hF46,"Life icon");
        pu_active=1;
        pixel(400,300,12'hFFF,"Power-up border");
        pixel(405,305,12'hF46,"Extra life RGB");
        pu_type=2; pixel(405,305,12'h0BF,"Expand RGB");
        pu_type=3; pixel(405,305,12'hFE0,"Bonus RGB");
        pu_active=0;

        // TC03: Kiem tra tat ca mau dang dung o tung cap do
        for(i=0;i<4;i=i+1) begin
            bc=i; bg=i; pc=i;
            pixel(320,354,ball_colors[i],"Equipped BALL RGB");
            pixel(300,390,pad_colors[i],"Equipped PADDLE RGB");
            for(j=1;j<=3;j=j+1) begin
                level=j;
                pixel(250,300,bg_colors[i],"BACKGROUND unchanged across levels");
            end
        end

        // TC04: Kiem tra mau chu thong bao trang thai
        bc=0; bg=0; pc=0; level=1;
        state=0; pixel(266,220,12'hFF4,"START text");
        state=2; pixel(262,220,12'hFF4,"PAUSE text");
        state=3; pixel(218,220,12'hF33,"GAME OVER text");
        state=4; pixel(286,220,12'h3F3,"WIN text");
        state=6; pixel(154,220,12'hFF4,"LEVEL COMPLETE text");

        // TC05: Kiem tra chu, lua chon va xem truoc mau trong Shop
        state=5; cursor=0; preview=0; owned=1;
        pixel(130,150,12'hFFF,"Shop border");
        pixel(140,160,12'h113,"Shop background");
        pixel(148,200,12'hFD0,"Menu arrow");
        character(200,2,"B"); character(200,3,"A");
        character(200,4,"L"); character(200,5,"L");
        character(230,2,"B"); character(230,3,"A");
        character(230,4,"C"); character(230,5,"K");
        character(230,6,"G"); character(230,7,"R");
        character(230,8,"O"); character(230,9,"U");
        character(230,10,"N"); character(230,11,"D");
        character(260,2,"P"); character(260,3,"A");
        character(260,4,"D"); character(260,5,"D");
        character(260,6,"L"); character(260,7,"E");
        character(290,2,"E"); character(290,3,"X");
        character(290,4,"I"); character(290,5,"T");
        character(200,12," "); // Khong hien thi SEL

        preview=1; idx=0; owned=1;
        character(200,12,"O"); character(200,13,"N");
        pixel(367,200,12'h3F3,"Equipped ON green");
        character(290,0,"B"); character(290,1,"A");
        character(290,2,"C"); character(290,3,"K");

        idx=1; owned=1;
        character(200,12,"U"); character(200,13,"S");
        character(200,14,"E");
        owned=0; price=16'h0030; coin=16'h0020;
        character(200,12,"3"); character(200,13,"0");
        character(200,14,"C");
        pixel(364,200,12'hF44,"Locked price red: insufficient");
        coin=16'h0030;
        pixel(364,200,12'h3F3,"Locked price green: sufficient");
        price=16'h0150;
        character(200,12,"1"); character(200,13,"5");
        character(200,14,"0"); character(200,15,"C");

        // TC06: Mau xem truoc doc lap voi mau dang dung
        for(i=0;i<4;i=i+1) begin
            idx=i;
            cursor=0;
            pixel(480,210,ball_colors[i],"BALL preview");
            cursor=1;
            level=3;
            pixel(480,240,bg_colors[i],"BACKGROUND preview at level 3");
            cursor=2;
            pixel(480,270,pad_colors[i],"PADDLE preview");
        end
        preview=0;
        pixel(480,210,ball_colors[0],"Menu returns to equipped BALL");
        pixel(480,240,bg_colors[0],"Menu returns to equipped BACKGROUND");
        pixel(480,270,pad_colors[0],"Menu returns to equipped PADDLE");

        $display("VIDEO RENDERER errors: %0d",errors);
        if(errors==0) $display("ALL VIDEO RENDERER TESTS PASSED");
        else $display("VIDEO RENDERER TEST FAILED");
        $finish;
    end
    initial begin #1000000; $display("FAIL: timeout"); $finish; end
endmodule
