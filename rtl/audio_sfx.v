module audio_sfx (
    input  wire clk,
    input  wire rst_n,
    input  wire mute,
    input  wire sfx_move,
    input  wire sfx_place,
    input  wire sfx_clear,
    input  wire sfx_defuse,
    input  wire sfx_explode,
    input  wire sfx_quiz_ok,
    input  wire sfx_quiz_bad,
    input  wire sfx_promote,
    input  wire sfx_win,
    input  wire sfx_gameover,
    input  wire sfx_bell,      // school chime: grade went up
    input  wire sfx_tick,      // grade A: 3-2-1 tick before the board rotates
    output wire aud_pwm,
    output wire aud_sd
);
    // Single 25 MHz PWM mono sound effects engine
    localparam [3:0] E_NONE = 4'd0, E_MOVE = 4'd1, E_PLACE = 4'd2, E_CLEAR = 4'd3,
                     E_DEFUSE = 4'd4, E_EXPLODE = 4'd5, E_QOK = 4'd6, E_QBAD = 4'd7,
                     E_PROMOTE = 4'd8, E_WIN = 4'd9, E_OVER = 4'd10, E_BELL = 4'd11,
                     E_TICK = 4'd12;

    reg [3:0] active_sfx;
    reg [1:0] step;
    reg [22:0] dur_cnt;
    reg [15:0] tone_cnt;
    reg sq;
    reg [7:0] pwm_cnt;
    reg [15:0] nz;        // noise LFSR for the pencil scratch
    reg [11:0] nz_div;

    // Half-period divider in 25 MHz cycles: 25M / (2 * freq)
    reg [15:0] half_period;
    always @(*) begin
        half_period = 16'd0;
        case (active_sfx)
            E_MOVE:    half_period = 16'd14205; // ~880 Hz blip
            E_PLACE:   half_period = 16'd0;                                  // pencil scratch (noise, see below)
            E_CLEAR:   half_period = (step == 2'd0) ? 16'd23889 : (step == 2'd1) ? 16'd18961 : 16'd15944; // C5-E5-G5
            E_DEFUSE:  half_period = (step == 2'd0) ? 16'd18961 : (step == 2'd1) ? 16'd14205 : 16'd11944; // E5-A5-C6
            E_EXPLODE: half_period = (step == 2'd0) ? 16'd45000 : (step == 2'd1) ? 16'd60000 : 16'd65000; // low rumble
            E_QOK:     half_period = (step == 2'd0) ? 16'd15944 : 16'd11944; // G5->C6
            E_QBAD:    half_period = (step == 2'd0) ? 16'd35000 : 16'd48000; // sad drop
            E_PROMOTE: half_period = (step == 2'd0) ? 16'd23889 : (step == 2'd1) ? 16'd18961 : (step == 2'd2) ? 16'd15944 : 16'd11944;
            E_WIN:     half_period = (step == 2'd0) ? 16'd18961 : (step == 2'd1) ? 16'd15944 : (step == 2'd2) ? 16'd11944 : 16'd9480;
            E_OVER:    half_period = (step == 2'd0) ? 16'd28409 : (step == 2'd1) ? 16'd33784 : 16'd42566;
            E_BELL:    half_period = (step == 2'd0) ? 16'd18961 : (step == 2'd1) ? 16'd23889 : (step == 2'd2) ? 16'd21283 : 16'd31888; // school chime E5-C5-D5-G4
            E_TICK:    half_period = (step == 2'd0) ? 16'd7972 : 16'd0;      // short G6 tick, then a short rest
            default:   half_period = 16'd0;
        endcase
    end

    wire [22:0] step_len = (active_sfx == E_MOVE) ? 23'd400000 :
                           (active_sfx == E_TICK) ? 23'd2500000 :
                           (active_sfx == E_PLACE) ? 23'd1250000 :
                           (active_sfx == E_BELL)  ? 23'd7000000 :
                           (active_sfx == E_WIN || active_sfx == E_PROMOTE) ? 23'd2500000 : 23'd2000000;
    wire [1:0] max_step = (active_sfx == E_MOVE) ? 2'd0 :
                          (active_sfx == E_PLACE || active_sfx == E_TICK || active_sfx == E_QOK || active_sfx == E_QBAD) ? 2'd1 :
                          (active_sfx == E_PROMOTE || active_sfx == E_WIN || active_sfx == E_BELL) ? 2'd3 : 2'd2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active_sfx <= E_NONE;
            step <= 2'd0;
            dur_cnt <= 23'd0;
            tone_cnt <= 16'd0;
            sq <= 1'b0;
            pwm_cnt <= 8'd0;
            nz <= 16'hACE1;
            nz_div <= 12'd0;
        end else begin
            pwm_cnt <= pwm_cnt + 8'd1;
            // noise: two pencil strokes, the second one a little lower
            nz_div <= nz_div + 12'd1;
            if ((step == 2'd0) ? (nz_div[10:0] == 11'd0) : (nz_div == 12'd0))
                nz <= {nz[14:0], nz[15] ^ nz[13] ^ nz[12] ^ nz[10]};

            // Priority trigger
            if (sfx_win) begin active_sfx <= E_WIN; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_gameover) begin active_sfx <= E_OVER; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_explode) begin active_sfx <= E_EXPLODE; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_bell) begin active_sfx <= E_BELL; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_promote && active_sfx != E_BELL) begin active_sfx <= E_PROMOTE; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_defuse) begin active_sfx <= E_DEFUSE; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_clear) begin active_sfx <= E_CLEAR; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_quiz_ok) begin active_sfx <= E_QOK; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_quiz_bad) begin active_sfx <= E_QBAD; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_tick) begin active_sfx <= E_TICK; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_place) begin active_sfx <= E_PLACE; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (sfx_move && active_sfx == E_NONE) begin active_sfx <= E_MOVE; step <= 2'd0; dur_cnt <= 23'd0; end
            else if (active_sfx != E_NONE) begin
                if (dur_cnt >= step_len) begin
                    dur_cnt <= 23'd0;
                    if (step >= max_step) active_sfx <= E_NONE;
                    else step <= step + 2'd1;
                end else begin
                    dur_cnt <= dur_cnt + 23'd1;
                end
            end

            if (active_sfx == E_NONE || half_period == 16'd0) begin
                tone_cnt <= 16'd0;
                sq <= 1'b0;
            end else if (tone_cnt >= half_period) begin
                tone_cnt <= 16'd0;
                sq <= ~sq;
            end else begin
                tone_cnt <= tone_cnt + 16'd1;
            end
        end
    end

    // the chime fades out on every note like a bell; the pencil scratch is quieter noise
    wire [6:0] bell_amp = 7'd64 - {1'b0, dur_cnt[22:17]};
    wire [7:0] sample = (active_sfx == E_NONE || mute) ? 8'd128 :
                        (active_sfx == E_PLACE) ? (nz[0] ? 8'd164 : 8'd92) :
                        (active_sfx == E_BELL)  ? (sq ? (8'd128 + {1'b0, bell_amp}) : (8'd128 - {1'b0, bell_amp})) :
                        (sq ? 8'd192 : 8'd64);
    assign aud_pwm = (pwm_cnt < sample);
    assign aud_sd  = rst_n && !mute;
endmodule
