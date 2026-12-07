module placement_check (
    input  wire [24:0] shape_mask,
    input  wire [2:0] cursor_col,
    input  wire [2:0] cursor_row,
    input  wire [63:0] occupied,
    output reg  [63:0] placed_mask,
    output reg  fits
);
    integer s, sr, sc, br, bc;
    reg oob;
    always @(*) begin
        placed_mask = 64'd0;
        oob = 1'b0;
        for (s = 0; s < 25; s = s + 1) begin
            if (shape_mask[s]) begin
                sr = s / 5;
                sc = s % 5;
                br = cursor_row + sr;
                bc = cursor_col + sc;
                if (br > 7 || bc > 7) oob = 1'b1;
                else placed_mask[br * 8 + bc] = 1'b1;
            end
        end
        fits = !oob && ((placed_mask & occupied) == 64'd0);
    end
endmodule
