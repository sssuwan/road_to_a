module board_reg (
    input  wire clk,
    input  wire rst_n,
    input  wire place_en,
    input  wire [63:0] place_mask,
    input  wire [2:0] place_color,
    input  wire clear_en,
    input  wire [63:0] clear_mask,
    input  wire clear_force,       // 1 = remove cells completely (new game, hammer); 0 = line clear (Ice 2 cracks)
    input  wire melt_en,
    input  wire ice_set_en,
    input  wire [63:0] ice_mask,
    input  wire [63:0] ice2_mask,  // Ice 2 cells set together with ice_set_en
    input  wire explode_en,
    input  wire [2:0] explode_row,
    input  wire [2:0] explode_col,
    input  wire rotate_en,
    output reg  [63:0] occupied,
    output reg  [191:0] color,
    output reg  [63:0] ice,
    output reg  [63:0] ice2        // Ice 2: thick ice, needs two line clears
);
    integer i, r, c;
    reg [63:0] exp_mask;
    reg [63:0] new_occ, new_ice, new_ice2, gone;
    reg [191:0] new_color;

    always @(*) begin
        exp_mask = 64'd0;
        for (r = 0; r < 8; r = r + 1) exp_mask[r * 8 + explode_col] = 1'b1;
        for (c = 0; c < 8; c = c + 1) exp_mask[explode_row * 8 + c] = 1'b1;
    end

    always @(*) begin
        new_occ = occupied;
        new_ice = ice;
        new_ice2 = ice2;
        new_color = color;
        gone = 64'd0;
        if (place_en) begin
            new_occ = occupied | place_mask;
            for (i = 0; i < 64; i = i + 1)
                if (place_mask[i]) new_color[i * 3 +: 3] = place_color;
        end
        if (clear_en) begin
            // A line clear only cracks Ice 2 cells (they stay as normal blocks);
            // a forced clear (new game / hammer) removes everything in the mask.
            gone = clear_force ? clear_mask : (clear_mask & ~ice2);
            new_occ = new_occ & ~gone;
            new_ice = new_ice & ~clear_mask;
            new_ice2 = new_ice2 & ~clear_mask;
            for (i = 0; i < 64; i = i + 1)
                if (gone[i]) new_color[i * 3 +: 3] = 3'd0;
        end
        if (explode_en) begin
            new_occ = new_occ & ~exp_mask;
            new_ice = new_ice & ~exp_mask;
            new_ice2 = new_ice2 & ~exp_mask;
            for (i = 0; i < 64; i = i + 1)
                if (exp_mask[i]) new_color[i * 3 +: 3] = 3'd0;
        end
        if (rotate_en) begin
            new_occ = 64'd0;
            new_ice = 64'd0;
            new_ice2 = 64'd0;
            for (r = 0; r < 8; r = r + 1) begin
                for (c = 0; c < 8; c = c + 1) begin
                    new_occ[r * 8 + c] = occupied[(7 - c) * 8 + r];
                    new_ice[r * 8 + c] = ice[(7 - c) * 8 + r];
                    new_ice2[r * 8 + c] = ice2[(7 - c) * 8 + r];
                    new_color[(r * 8 + c) * 3 +: 3] = color[((7 - c) * 8 + r) * 3 +: 3];
                end
            end
        end
        if (melt_en) new_ice = 64'd0;
        if (ice_set_en) begin
            new_ice  = new_ice | ice_mask;
            new_ice2 = new_ice2 | ice2_mask;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            occupied <= 64'd0;
            color <= 192'd0;
            ice <= 64'd0;
            ice2 <= 64'd0;
        end else begin
            occupied <= new_occ;
            color <= new_color;
            ice <= new_ice;
            ice2 <= new_ice2;
        end
    end
endmodule
