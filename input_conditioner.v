module input_conditioner #(parameter DEBOUNCE_CYCLES = 250000) (
    input  wire clk,
    input  wire rst_n,
    input  wire [4:0] btn,
    output wire [4:0] pulse
);
    genvar i;
    generate
        for (i = 0; i < 5; i = i + 1) begin : g_btn
            reg [1:0] sync;
            reg stable_state;
            reg [17:0] cnt;
            reg one;
            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    sync         <= 2'd0;
                    stable_state <= 1'b0;
                    cnt          <= 18'd0;
                    one          <= 1'b0;
                end else begin
                    sync <= {sync[0], btn[i]};
                    one  <= 1'b0;
                    if (sync[1] != stable_state) begin
                        if (cnt >= DEBOUNCE_CYCLES - 1) begin
                            stable_state <= sync[1];
                            cnt <= 18'd0;
                            if (sync[1] == 1'b1) one <= 1'b1;
                        end else begin
                            cnt <= cnt + 18'd1;
                        end
                    end else begin
                        cnt <= 18'd0;
                    end
                end
            end
            assign pulse[i] = one;
        end
    endgenerate
endmodule
