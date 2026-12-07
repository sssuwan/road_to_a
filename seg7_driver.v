module seg7_driver #(parameter DIV = 25000) (
    input  wire clk,
    input  wire rst_n,
    input  wire [13:0] score,
    input  wire [2:0] grade,
    input  wire [5:0] move_time,
    input  wire move_en,
    input  wire [3:0] bomb_count,
    input  wire bomb_active,
    output reg  [7:0] an,
    output reg  [6:0] seg,
    output reg  dp
);
    wire [3:0] sth, shu, ste, son;
    wire [3:0] mte, mon;
    bin2bcd u_score(.bin(score), .th(sth), .hu(shu), .te(ste), .on(son));
    bin2bcd u_move(.bin({8'd0, move_time}), .th(), .hu(), .te(mte), .on(mon));

    reg [15:0] presc;
    reg [2:0] dig;
    reg [4:0] digit;
    reg [6:0] gseg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            presc <= 16'd0;
            dig <= 3'd0;
        end else if (presc == 16'd0) begin
            dig <= dig + 3'd1;
            presc <= DIV - 1;
        end else begin
            presc <= presc - 16'd1;
        end
    end

    // Nexys A7: AN[7] = leftmost, AN[0] = rightmost
    // Spec: 7-6 move timer | 5 grade (F,d,C,b,A) | 4 bomb count | 3-0 score
    always @(*) begin
        case (dig)
            3'd7: digit = move_en ? {1'b0, mte} : 5'h10; // '-' if OFF
            3'd6: digit = move_en ? {1'b0, mon} : 5'h10;
            3'd5: digit = (grade == 3'd0) ? 5'h0a :
                          (grade == 3'd1) ? 5'h0b :
                          (grade == 3'd2) ? 5'h0c :
                          (grade == 3'd3) ? 5'h0d : 5'h0e;
            3'd4: digit = bomb_active ? {1'b0, bomb_count} : 5'h0f;
            3'd3: digit = {1'b0, sth};
            3'd2: digit = {1'b0, shu};
            3'd1: digit = {1'b0, ste};
            3'd0: digit = {1'b0, son};
        endcase
        case (digit)
            5'h00: gseg = 7'b0000001; // 0
            5'h01: gseg = 7'b1001111; // 1
            5'h02: gseg = 7'b0010010; // 2
            5'h03: gseg = 7'b0000110; // 3
            5'h04: gseg = 7'b1001100; // 4
            5'h05: gseg = 7'b0100100; // 5
            5'h06: gseg = 7'b0100000; // 6
            5'h07: gseg = 7'b0001111; // 7
            5'h08: gseg = 7'b0000000; // 8
            5'h09: gseg = 7'b0000100; // 9
            5'h0a: gseg = 7'b0111000; // F
            5'h0b: gseg = 7'b1000010; // d
            5'h0c: gseg = 7'b0110001; // C
            5'h0d: gseg = 7'b1100000; // b
            5'h0e: gseg = 7'b0001000; // A
            5'h10: gseg = 7'b1111110; // '-'
            default: gseg = 7'b1111111; // blank
        endcase
        an = 8'hff;
        an[dig] = 1'b0;
        seg = gseg;
        dp = 1'b1;
    end
endmodule
