module tb_board_reg;
    reg clk = 0, rst_n = 0;
    reg place_en = 0, clear_en = 0, melt_en = 0, ice_set_en = 0, explode_en = 0, rotate_en = 0;
    reg [63:0] place_mask = 0, clear_mask = 0, ice_mask = 0;
    reg [2:0] place_color = 0;
    reg [2:0] explode_row = 0, explode_col = 0;
    wire [63:0] occupied, ice;
    wire [191:0] color;
    reg fail = 0;
    board_reg dut(.clk(clk), .rst_n(rst_n), .place_en(place_en), .place_mask(place_mask),
        .place_color(place_color), .clear_en(clear_en), .clear_mask(clear_mask), .clear_force(1'b0),
        .melt_en(melt_en), .ice_set_en(ice_set_en), .ice_mask(ice_mask), .ice2_mask(64'd0),
        .explode_en(explode_en), .explode_row(explode_row), .explode_col(explode_col),
        .rotate_en(rotate_en), .occupied(occupied), .color(color), .ice(ice), .ice2());
    always #5 clk = ~clk;
    task step; begin #1; @(posedge clk); #1; end endtask
    initial begin
        rst_n = 0; repeat (2) @(posedge clk); rst_n = 1;
        place_en = 1; place_mask = 64'h00000000000000F0; place_color = 3'd5; step;
        place_en = 0;
        if (occupied !== 64'hF0 || color[2:0] !== 3'd0 || color[5*3 +: 3] !== 3'd5) fail = 1;
        ice_set_en = 1; ice_mask = 64'h000000000000000C; step; ice_set_en = 0;
        if (ice !== 64'hC) fail = 1;
        melt_en = 1; step; melt_en = 0;
        if (ice !== 64'd0) fail = 1;
        clear_en = 1; clear_mask = 64'h0000000000000030; step; clear_en = 0;
        if (occupied !== 64'hC0) fail = 1;
        explode_row = 3'd1; explode_col = 3'd1; explode_en = 1; step; explode_en = 0;
        if (occupied[15] !== 1'b0 || occupied[8] !== 1'b0) fail = 1;
        if (fail) $display("FAIL board_reg"); else $display("PASS board_reg");
        $finish;
    end
endmodule
