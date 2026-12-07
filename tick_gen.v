module tick_gen #(parameter TICK_CYCLES = 25000000) (
    input  wire clk,
    input  wire rst_n,
    output reg  tick
);
    reg [31:0] cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt  <= 32'd0;
            tick <= 1'b0;
        end else if (cnt == TICK_CYCLES - 1) begin
            cnt  <= 32'd0;
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 32'd1;
            tick <= 1'b0;
        end
    end
endmodule
