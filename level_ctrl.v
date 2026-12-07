module level_ctrl (
    input  wire clk,
    input  wire rst_n,
    input  wire chk_en,
    input  wire demote_en,
    input  wire start_load,
    input  wire [2:0] start_grade,
    input  wire [13:0] score,
    output reg  [2:0] grade,
    output reg  [13:0] floor,
    output reg  move_en,
    output reg  ice_en,
    output reg  bomb_en
);
    wire [2:0] safe_start = (start_grade > 3'd4) ? 3'd4 : start_grade;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            grade <= 3'd0;
        end else if (start_load) begin
            grade <= safe_start;
        end else if (demote_en) begin
            grade <= (grade > 3'd0) ? (grade - 3'd1) : 3'd0;
        end else if (chk_en) begin
            if (score >= 14'd1200) grade <= 3'd4;
            else if (score >= 14'd750) grade <= 3'd3;
            else if (score >= 14'd400) grade <= 3'd2;
            else if (score >= 14'd150) grade <= 3'd1;
            else grade <= 3'd0;
        end
    end

    always @(*) begin
        case (grade)
            3'd0: floor = 14'd0;
            3'd1: floor = 14'd150;
            3'd2: floor = 14'd400;
            3'd3: floor = 14'd750;
            3'd4: floor = 14'd1200;
            default: floor = 14'd0;
        endcase
        move_en = (grade >= 3'd1);
        ice_en = (grade == 3'd1 || grade == 3'd3 || grade == 3'd4);
        bomb_en = (grade >= 3'd2);
    end
endmodule
