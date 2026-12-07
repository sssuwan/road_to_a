module vga_sync (
    input  wire clk,
    input  wire rst_n,
    output reg  hs,
    output reg  vs,
    output reg  video_on,
    output reg  [9:0] x,
    output reg  [9:0] y
);
    parameter H_VIS = 640, H_FP = 16, H_SYNC = 96, H_BP = 48, H_TOT = 800;
    parameter V_VIS = 480, V_FP = 10, V_SYNC = 2, V_BP = 33, V_TOT = 525;

    reg [9:0] hc;
    reg [9:0] vc;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) hc <= 10'd0;
        else if (hc == H_TOT - 1) hc <= 10'd0;
        else hc <= hc + 10'd1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) vc <= 10'd0;
        else if (hc == H_TOT - 1) begin
            if (vc == V_TOT - 1) vc <= 10'd0;
            else vc <= vc + 10'd1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hs <= 1'b1; vs <= 1'b1; video_on <= 1'b0;
            x <= 10'd0; y <= 10'd0;
        end else begin
            hs <= ~((hc >= H_VIS + H_FP) && (hc < H_VIS + H_FP + H_SYNC));
            vs <= ~((vc >= V_VIS + V_FP) && (vc < V_VIS + V_FP + V_SYNC));
            video_on <= (hc < H_VIS) && (vc < V_VIS);
            x <= hc;
            y <= vc;
        end
    end
endmodule
