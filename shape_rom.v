module shape_rom (
    input  wire [3:0] idx,
    output reg  [24:0] mask,
    output reg  [2:0] color,
    output reg  [2:0] width,
    output reg  [2:0] height
);
    // Colors (Block Blast vibrant palette):
    // 1=Emerald, 2=Ruby Red, 3=Cyan, 4=Orange, 5=Magenta, 6=Royal Blue, 7=Gold
    always @(*) begin
        case (idx)
            4'd0:  begin mask = 25'h0000063; color = 3'd4; width = 3'd2; height = 3'd2; end // 2x2 square
            4'd1:  begin mask = 25'h000000F; color = 3'd3; width = 3'd4; height = 3'd1; end // 1x4 horiz
            4'd2:  begin mask = 25'h0008421; color = 3'd6; width = 3'd1; height = 3'd4; end // 4x1 vert
            4'd3:  begin mask = 25'h0001C21; color = 3'd5; width = 3'd3; height = 3'd3; end // 3x3 L
            4'd4:  begin mask = 25'h0001C84; color = 3'd2; width = 3'd3; height = 3'd3; end // 3x3 J
            4'd5:  begin mask = 25'h0000847; color = 3'd7; width = 3'd3; height = 3'd3; end // 3x3 T
            4'd6:  begin mask = 25'h0001CE7; color = 3'd1; width = 3'd3; height = 3'd3; end // 3x3 square
            4'd7:  begin mask = 25'h0000007; color = 3'd7; width = 3'd3; height = 3'd1; end // 1x3 horiz
            4'd8:  begin mask = 25'h0000421; color = 3'd6; width = 3'd1; height = 3'd3; end // 3x1 vert
            4'd9:  begin mask = 25'h0000001; color = 3'd3; width = 3'd1; height = 3'd1; end // 1x1 dot
            4'd10: begin mask = 25'h0000003; color = 3'd4; width = 3'd2; height = 3'd1; end // 1x2 horiz
            4'd11: begin mask = 25'h0000021; color = 3'd2; width = 3'd1; height = 3'd2; end // 2x1 vert
            4'd12: begin mask = 25'h0000066; color = 3'd1; width = 3'd3; height = 3'd2; end // S
            4'd13: begin mask = 25'h00000C3; color = 3'd5; width = 3'd3; height = 3'd2; end // Z
            4'd14: begin mask = 25'h00008E2; color = 3'd7; width = 3'd3; height = 3'd3; end // Plus
            4'd15: begin mask = 25'h00000E7; color = 3'd4; width = 3'd3; height = 3'd2; end // 2x3 rect
        endcase
    end
endmodule
