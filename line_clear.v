module line_clear (
    input  wire [63:0] occupied,
    input  wire [63:0] ice,
    output reg  [63:0] clear_mask,
    output reg  [4:0] n,
    output reg  blocked_by_ice
);
    integer r, c;
    reg [7:0] rowbits, colbits, irowbits, icolbits;
    reg full_row [0:7];
    reg full_col [0:7];
    always @(*) begin
        blocked_by_ice = 1'b0;
        for (r = 0; r < 8; r = r + 1) begin
            rowbits = occupied[r * 8 +: 8];
            irowbits = ice[r * 8 +: 8];
            full_row[r] = (rowbits == 8'hff) && (irowbits == 8'd0);
            if ((rowbits == 8'hff) && (irowbits != 8'd0)) blocked_by_ice = 1'b1;
        end
        for (c = 0; c < 8; c = c + 1) begin
            colbits = 8'd0;
            icolbits = 8'd0;
            for (r = 0; r < 8; r = r + 1) begin
                colbits[r] = occupied[r * 8 + c];
                icolbits[r] = ice[r * 8 + c];
            end
            full_col[c] = (colbits == 8'hff) && (icolbits == 8'd0);
            if ((colbits == 8'hff) && (icolbits != 8'd0)) blocked_by_ice = 1'b1;
        end
        clear_mask = 64'd0;
        n = 5'd0;
        for (r = 0; r < 8; r = r + 1)
            if (full_row[r]) begin
                clear_mask = clear_mask | (64'hff << (r * 8));
                n = n + 5'd1;
            end
        for (c = 0; c < 8; c = c + 1)
            if (full_col[c]) begin
                for (r = 0; r < 8; r = r + 1) clear_mask[r * 8 + c] = 1'b1;
                n = n + 5'd1;
            end
    end
endmodule
