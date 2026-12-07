module score_unit (
    input  wire clk,
    input  wire rst_n,
    input  wire [13:0] floor,
    input  wire load_en,
    input  wire [13:0] load_val,
    input  wire add_en,
    input  wire [13:0] add_amt,
    input  wire sub_en,
    input  wire [13:0] sub_amt,
    output reg  [13:0] score
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) score <= 14'd0;
        else if (load_en) score <= load_val;
        else if (add_en) begin
            if (score + add_amt > 14'd9999) score <= 14'd9999;
            else score <= score + add_amt;
        end else if (sub_en) begin
            if (score < floor + sub_amt) score <= floor;
            else score <= score - sub_amt;
        end
    end
endmodule
