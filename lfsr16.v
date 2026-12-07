module lfsr16 #(parameter [15:0] SEED = 16'hACE1) (
    input  wire clk,
    input  wire rst_n,
    input  wire advance,
    input  wire [15:0] seed,
    output reg  [15:0] q
);
    wire fb = q[15] ^ q[14] ^ q[12] ^ q[3];
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) q <= (SEED == 16'd0) ? 16'hACE1 : SEED;
        else if (advance) q <= {q[14:0], fb};
    end
endmodule
