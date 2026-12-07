module bin2bcd (
    input  wire [13:0] bin,
    output reg  [3:0] th,
    output reg  [3:0] hu,
    output reg  [3:0] te,
    output reg  [3:0] on
);
    integer i;
    reg [29:0] work;
    always @(*) begin
        work = {16'd0, bin};
        for (i = 0; i < 14; i = i + 1) begin
            if (work[29:26] > 4'd4) work[29:26] = work[29:26] + 4'd3;
            if (work[25:22] > 4'd4) work[25:22] = work[25:22] + 4'd3;
            if (work[21:18] > 4'd4) work[21:18] = work[21:18] + 4'd3;
            if (work[17:14] > 4'd4) work[17:14] = work[17:14] + 4'd3;
            work = work << 1;
        end
        th = work[29:26];
        hu = work[25:22];
        te = work[21:18];
        on = work[17:14];
    end
endmodule
