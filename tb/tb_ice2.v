// Ice 2 (thick ice) in board_reg: a line clear only cracks it, the second clear removes it,
// melting leaves it alone, a forced clear (hammer / new game) removes it at once, rotation moves it.
module tb_ice2;
    reg clk = 0, rst_n = 0;
    reg place_en = 0, clear_en = 0, clear_force = 0, melt_en = 0, ice_set_en = 0, explode_en = 0, rotate_en = 0;
    reg [63:0] place_mask = 0, clear_mask = 0, ice_mask = 0, ice2_mask = 0;
    reg [2:0] place_color = 0;
    reg [2:0] explode_row = 0, explode_col = 0;
    wire [63:0] occupied, ice, ice2;
    wire [191:0] color;
    integer fail = 0;
    board_reg dut(.clk(clk), .rst_n(rst_n), .place_en(place_en), .place_mask(place_mask),
        .place_color(place_color), .clear_en(clear_en), .clear_mask(clear_mask), .clear_force(clear_force),
        .melt_en(melt_en), .ice_set_en(ice_set_en), .ice_mask(ice_mask), .ice2_mask(ice2_mask),
        .explode_en(explode_en), .explode_row(explode_row), .explode_col(explode_col),
        .rotate_en(rotate_en), .occupied(occupied), .color(color), .ice(ice), .ice2(ice2));
    always #5 clk = ~clk;
    task step; begin #1; @(posedge clk); #1; end endtask
    task chk; input c; input integer id; begin
        if (!c && fail == 0) begin fail = id; $display("  check %0d failed: occ=%h ice=%h ice2=%h", id, occupied, ice, ice2); end
    end endtask
    initial begin
        rst_n = 0; repeat (2) @(posedge clk); rst_n = 1;
        // row 0 full, cell 3 becomes Ice 2, cell 6 normal ice
        place_en = 1; place_mask = 64'hFF; place_color = 3'd3; step; place_en = 0;
        ice_set_en = 1; ice_mask = 64'h40; ice2_mask = 64'h08; step; ice_set_en = 0;
        chk(ice === 64'h40 && ice2 === 64'h08, 1);
        // melting removes normal ice only
        melt_en = 1; step; melt_en = 0;
        chk(ice === 64'd0 && ice2 === 64'h08, 2);
        // 1st line clear: Ice 2 cell cracks and stays as a normal block (colour kept)
        clear_en = 1; clear_mask = 64'hFF; step; clear_en = 0;
        chk(occupied === 64'h08 && ice2 === 64'd0, 3);
        chk(color[3*3 +: 3] === 3'd3 && color[0 +: 3] === 3'd0, 4);
        // 2nd line clear removes it
        place_en = 1; place_mask = 64'hF7; step; place_en = 0;
        chk(occupied === 64'hFF, 5);
        clear_en = 1; clear_mask = 64'hFF; step; clear_en = 0;
        chk(occupied === 64'd0, 6);
        // a forced clear (hammer) removes an Ice 2 cell at once
        place_en = 1; place_mask = 64'h20; step; place_en = 0;
        ice_set_en = 1; ice_mask = 64'd0; ice2_mask = 64'h20; step; ice_set_en = 0;
        clear_en = 1; clear_force = 1; clear_mask = 64'h20; step; clear_en = 0; clear_force = 0;
        chk(occupied === 64'd0 && ice2 === 64'd0, 7);
        // rotation moves Ice 2 with its cell: (r0,c0) -> (r0,c7)
        place_en = 1; place_mask = 64'h01; step; place_en = 0;
        ice_set_en = 1; ice2_mask = 64'h01; step; ice_set_en = 0;
        rotate_en = 1; step; rotate_en = 0;
        chk(occupied === 64'h80 && ice2 === 64'h80, 8);
        // an explosion clears it like any other cell
        explode_row = 3'd0; explode_col = 3'd0; explode_en = 1; step; explode_en = 0;
        chk(occupied === 64'd0 && ice2 === 64'd0, 9);
        if (fail) $display("FAIL ice2: check %0d", fail); else $display("PASS ice2");
        $finish;
    end
endmodule
