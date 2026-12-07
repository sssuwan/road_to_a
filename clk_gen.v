module clk_gen (
    input  wire clk_in,
    input  wire rst_n,
    output wire clk_out,
    output wire locked
);
`ifdef SYNTHESIS
    wire clk_in_buf;
    wire clk_fb;
    wire clk_fb_buf;
    wire clk25_raw;

    IBUF u_ibuf (
        .I(clk_in),
        .O(clk_in_buf)
    );

    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"),
        .CLKFBOUT_MULT_F(10.0),
        .CLKFBOUT_PHASE(0.0),
        .CLKIN1_PERIOD(10.0),
        .CLKOUT0_DIVIDE_F(40.0),
        .CLKOUT0_DUTY_CYCLE(0.5),
        .CLKOUT0_PHASE(0.0),
        .DIVCLK_DIVIDE(1),
        .REF_JITTER1(0.010),
        .STARTUP_WAIT("FALSE")
    ) u_mmcm (
        .CLKOUT0(clk25_raw),
        .CLKOUT0B(),
        .CLKOUT1(),
        .CLKOUT1B(),
        .CLKOUT2(),
        .CLKOUT2B(),
        .CLKOUT3(),
        .CLKOUT3B(),
        .CLKOUT4(),
        .CLKOUT5(),
        .CLKOUT6(),
        .CLKFBOUT(clk_fb),
        .CLKFBOUTB(),
        .LOCKED(locked),
        .CLKIN1(clk_in_buf),
        .PWRDWN(1'b0),
        .RST(1'b0),
        .CLKFBIN(clk_fb_buf)
    );

    BUFG u_bufg_fb (
        .I(clk_fb),
        .O(clk_fb_buf)
    );

    BUFG u_bufg_out (
        .I(clk25_raw),
        .O(clk_out)
    );
`else
    reg [1:0] div = 2'd0;
    always @(posedge clk_in or negedge rst_n) begin
        if (!rst_n) div <= 2'd0;
        else div <= div + 2'd1;
    end
    assign clk_out = div[1];
    assign locked  = 1'b1;
`endif
endmodule
