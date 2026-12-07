module sec_timer #(parameter START = 20) (
    input  wire clk,
    input  wire rst_n,
    input  wire load,
    input  wire en,
    input  wire tick,
    output wire zero,
    output reg  [7:0] value
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) value <= START[7:0];
        else if (load) value <= START[7:0];
        else if (en && tick && value != 8'd0) value <= value - 8'd1;
    end
    assign zero = (value == 8'd0);
endmodule
