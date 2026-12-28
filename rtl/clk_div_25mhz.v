`timescale 1ns / 1ps
module clk_div_25mhz (
    input wire clk_100mhz,
    output wire clk_25mhz
);
    (* KEEP = "TRUE" *) reg [1:0] div_cnt = 2'd0;
    always @(posedge clk_100mhz)
        div_cnt <= div_cnt + 2'd1;
    assign clk_25mhz = div_cnt[1];
endmodule
