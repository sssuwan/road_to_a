module bomb_ctrl (
    input  wire clk,
    input  wire rst_n,
    input  wire trigger,
    input  wire finish,
    input  wire rotate_en,
    input  wire [63:0] occupied,
    input  wire [15:0] rand,
    input  wire move_pulse,
    input  wire [63:0] clear_mask,
    input  wire clear_valid,
    output reg  active,
    output reg  [5:0] pos,
    output reg  [3:0] count,
    output wire defused,
    output wire exploded
);
    integer k;
    reg [5:0] newpos;
    reg found;

    always @(*) begin
        newpos = rand[5:0];
        found = 1'b0;
        for (k = 0; k < 64; k = k + 1) begin
            if (!found && !occupied[(rand[5:0] + k[5:0]) & 6'd63]) begin
                newpos = (rand[5:0] + k[5:0]) & 6'd63;
                found = 1'b1;
            end
        end
    end

    assign defused = active && clear_valid && clear_mask[pos];
    assign exploded = active && (count == 4'd0) && !defused;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active <= 1'b0;
            count <= 4'd0;
            pos <= 6'd0;
        end else begin
            if (finish) begin
                active <= 1'b0;
                count <= 4'd0;
            end else if (trigger && !active && found) begin
                active <= 1'b1;
                count <= 4'd8;
                pos <= newpos;
            end else if (active && defused) begin
                active <= 1'b0;
                count <= 4'd0;
            end else if (active && move_pulse) begin
                if (count > 4'd0) count <= count - 4'd1;
            end else if (active && rotate_en) begin
                // 90 deg CW: new_r = old_c, new_c = 7 - old_r
                pos <= {pos[2:0], 3'd7 - pos[5:3]};
            end
        end
    end
endmodule
