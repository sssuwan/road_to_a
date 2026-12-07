module quiz_gen #(parameter QUIZ_SEC = 15) (
    input  wire clk,
    input  wire rst_n,
    input  wire start,
    input  wire clear,
    input  wire submit,
    input  wire tick,
    input  wire [15:0] rand,
    input  wire [3:0] ans,
    output reg  active,
    output reg  [3:0] a,
    output reg  [3:0] b,
    output reg  [1:0] op,
    output reg  [3:0] result,
    output reg  [6:0] time_left,
    output reg  correct,
    output reg  wrong,
    output reg  timeout
);
    wire [3:0] na = rand[3:0];
    wire [3:0] nb = rand[7:4];
    wire [1:0] nop = rand[9:8];
    wire [3:0] nres = (nop == 2'd0) ? (na & nb) :
                      (nop == 2'd1) ? (na | nb) :
                      (nop == 2'd2) ? (na ^ nb) : (na + nb);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active <= 1'b0;
            a <= 4'd0; b <= 4'd0; op <= 2'd0; result <= 4'd0;
            time_left <= QUIZ_SEC[6:0];
            correct <= 1'b0; wrong <= 1'b0; timeout <= 1'b0;
        end else begin
            correct <= 1'b0;
            wrong <= 1'b0;
            timeout <= 1'b0;
            if (clear) begin
                active <= 1'b0;
            end else if (start) begin
                a <= na; b <= nb; op <= nop; result <= nres;
                time_left <= QUIZ_SEC[6:0];
                active <= 1'b1;
            end else if (active) begin
                if (submit) begin
                    if (ans == result) correct <= 1'b1;
                    else wrong <= 1'b1;
                    active <= 1'b0;
                end else if (tick) begin
                    if (time_left <= 7'd1) begin
                        time_left <= 7'd0;
                        timeout <= 1'b1;
                        active <= 1'b0;
                    end else begin
                        time_left <= time_left - 7'd1;
                    end
                end
            end
        end
    end
endmodule
