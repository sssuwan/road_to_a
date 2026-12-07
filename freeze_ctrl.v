module freeze_ctrl (
    input  wire clk,
    input  wire rst_n,
    input  wire trigger,
    input  wire [63:0] occupied,
    input  wire [15:0] rand,
    output reg  [63:0] ice_mask,
    output reg  valid,
    output reg  done
);
    // TDM 64-step sequential scanner: 1 cell per clock (eliminates 64x unrolled adder chain)
    reg scanning;
    reg [5:0] step_k;
    reg [5:0] start_pos;
    reg [1:0] found;
    reg [63:0] pick;

    wire [5:0] idx = start_pos + step_k;
    wire hit = occupied[idx];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scanning  <= 1'b0;
            step_k    <= 6'd0;
            start_pos <= 6'd0;
            found     <= 2'd0;
            pick      <= 64'd0;
            ice_mask  <= 64'd0;
            valid     <= 1'b0;
            done      <= 1'b0;
        end else begin
            done <= 1'b0;
            if (trigger && !scanning) begin
                scanning  <= 1'b1;
                step_k    <= 6'd0;
                start_pos <= rand[5:0];
                found     <= 2'd0;
                pick      <= 64'd0;
                valid     <= 1'b0;
            end else if (scanning) begin
                if (hit && found < 2'd3) begin
                    pick[idx] <= 1'b1;
                    found <= found + 2'd1;
                    if (found == 2'd2) begin
                        // Reached 3 cells!
                        ice_mask <= pick | (64'd1 << idx);
                        valid    <= 1'b1;
                        done     <= 1'b1;
                        scanning <= 1'b0;
                    end else if (step_k == 6'd63) begin
                        ice_mask <= pick | (64'd1 << idx);
                        valid    <= 1'b0;
                        done     <= 1'b1;
                        scanning <= 1'b0;
                    end else begin
                        step_k <= step_k + 6'd1;
                    end
                end else if (step_k == 6'd63) begin
                    ice_mask <= pick;
                    valid    <= (found == 2'd3);
                    done     <= 1'b1;
                    scanning <= 1'b0;
                end else begin
                    step_k <= step_k + 6'd1;
                end
            end
        end
    end
endmodule
