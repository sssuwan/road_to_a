module game_ctrl #(
    parameter integer CLEAR_FX_CYCLES = 16,
    parameter integer CUTSCENE_CYCLES = 24,
    parameter integer AUTO_CYCLES = 8        // auto-play step delay (board: 0.5 s)
)(
    input  wire clk,
    input  wire rst_n,
    input  wire tick,
    input  wire pulse_u,
    input  wire pulse_d,
    input  wire pulse_l,
    input  wire pulse_r,
    input  wire pulse_c,
    input  wire [1:0] sel_sw,
    input  wire [3:0] ans_sw,
    input  wire [2:0] start_grade,
    input  wire demo_jump,
    input  wire [9:0] mouse_x,
    input  wire [9:0] mouse_y,
    input  wire mouse_btn_left,
    input  wire mouse_left_press,
    input  wire mouse_left_release,
    input  wire mouse_right_press,
    input  wire kbd_slot_set,
    input  wire [1:0] kbd_slot_val,
    input  wire kbd_cycle_slot,
    input  wire [2:0] drag_w,
    input  wire [2:0] drag_h,
    input  wire [63:0] ghost_mask,
    input  wire ghost_fits,
    input  wire [2:0] sel_shape_color,
    input  wire [63:0] clear_mask,
    input  wire [4:0] n_clear,
    input  wire [63:0] occupied,
    input  wire [63:0] ice,
    input  wire [63:0] freeze_mask,
    input  wire freeze_valid,
    input  wire freeze_done,
    input  wire bomb_active,
    input  wire [5:0] bomb_pos,
    input  wire [3:0] bomb_count,
    input  wire bomb_defused,
    input  wire bomb_exploded,
    input  wire quiz_correct,
    input  wire quiz_wrong,
    input  wire quiz_timeout,
    input  wire move_zero,
    input  wire ice_zero,
    input  wire rot_zero,
    input  wire [13:0] score,
    input  wire [2:0] grade,
    input  wire [15:0] rand,
    // Helpers, auto play
    input  wire shuffle_req,               // SW9 rising edge / keyboard R
    input  wire rules_req,                 // SW6 flipped: open / close the rules card of this grade
    input  wire hammer_req,                // SW8 rising edge / keyboard H
    input  wire auto_on,                   // SW7: auto play for the demo
    input  wire [4:0] pred_n,              // lines the scanned / ghost placement would clear
    input  wire pred_bomb,                 // ... and whether that clears the bomb line
    output wire scan_active,               // placement_check follows check_slot/row/col
    output reg  clear_custom,              // clear_en uses clear_mask_out and removes cells completely
    output reg  [1:0] shuf_cnt,            // SHUFFLE helpers left (0..3)
    output reg  [1:0] ham_cnt,             // HAMMER helpers left (0..3)
    output reg  [4:0] state,
    output reg  [2:0] cursor_col,
    output reg  [2:0] cursor_row,
    output reg  [2:0] slot_used,
    output reg  [1:0] sel_idx,
    output reg  dragging,
    output reg  [1:0] drag_slot,
    output reg  quiz_clear,
    output reg  quiz_click_submit,
    output reg  place_en,
    output reg  [2:0] place_color,
    output reg  clear_en,
    output reg  [63:0] clear_mask_out,
    output reg  melt_en,
    output reg  ice_set_en,
    output reg  explode_en,
    output reg  rotate_en,
    output reg  score_load_en,
    output reg  [13:0] score_load_val,
    output reg  score_add_en,
    output reg  [13:0] score_add_amt,
    output reg  score_sub_en,
    output reg  [13:0] score_sub_amt,
    output reg  lvl_chk_en,
    output reg  lvl_demote_en,
    output reg  freeze_trigger,
    output reg  bomb_trigger,
    output reg  bomb_finish,
    output reg  bomb_move_pulse,
    output reg  quiz_start,
    output reg  lfsr_advance,
    output reg  move_load,
    output reg  move_en,
    output reg  ice_load,
    output reg  ice_en,
    output reg  rot_load,
    output reg  rot_en,
    output reg  start_load,
    output reg  [3:0] tray0,
    output reg  [3:0] tray1,
    output reg  [3:0] tray2,
    output reg  [2:0] final_grade,
    output reg  [2:0] check_col,
    output reg  [2:0] check_row,
    output reg  [1:0] check_slot,
    output reg  [63:0] fx_mask,
    output reg  [4:0] fx_phase,
    output reg  [1:0] cut_mode,
    output reg  [2:0] cut_old_grade,
    output reg  [2:0] cut_new_grade,
    output reg  [13:0] cut_old_score,
    output reg  [13:0] cut_new_score,
    output reg  sfx_move,
    output reg  sfx_place,
    output reg  sfx_clear,
    output reg  sfx_defuse,
    output reg  sfx_explode,
    output reg  sfx_quiz_ok,
    output reg  sfx_quiz_bad,
    output reg  sfx_promote,
    output reg  sfx_win,
    output reg  sfx_gameover
);
    localparam [4:0] S_INIT = 5'd0, S_PLAY = 5'd1, S_PLACE = 5'd2, S_CLEAR = 5'd3;
    localparam [4:0] S_BOMB = 5'd4, S_EXPLODE = 5'd5, S_QUIZ = 5'd6, S_HAZARD = 5'd7;
    localparam [4:0] S_LEVEL = 5'd8, S_REFILL = 5'd9, S_CHECK = 5'd10, S_TIMEOUT = 5'd11;
    localparam [4:0] S_MELT = 5'd12, S_START = 5'd13, S_GAMEOVER = 5'd14, S_WIN = 5'd15;
    localparam [63:0] AUTO_ERASE = 64'h000000FFFF000000;   // show-mode rescue: rows 3 and 4
    localparam [4:0] S_ROTATE = 5'd16, S_CLEAR_FX = 5'd17, S_CUTSCENE = 5'd18;
    localparam [4:0] S_INFO = 5'd19;    // "new at this grade" card, waits for a click / BTNC
    localparam [4:0] S_SHUF = 5'd20;    // SHUFFLE: re-deal unused tray slots with blocks that fit
    localparam [4:0] S_HAMMER = 5'd21;  // HAMMER: pick a cell
    localparam [4:0] S_SMASH = 5'd22;   // HAMMER: remove the cell
    localparam [4:0] S_STUCK = 5'd23;   // no block fits, but helpers are left: ask before GAME OVER
    localparam [4:0] S_AUTO = 5'd24;    // auto play: scan all 192 placements for the best one
    localparam [4:0] S_RULES = 5'd25;   // rules card of the current grade (click PPEEM / SW6), back to PLAY

    localparam [25:0] CLEAR_STEP = (CLEAR_FX_CYCLES >= 32) ? (CLEAR_FX_CYCLES / 32) : 26'd1;
    localparam [25:0] CUT_STEP   = (CUTSCENE_CYCLES >= 32) ? (CUTSCENE_CYCLES / 32) : 26'd1;

    reg [7:0] check_cnt;
    reg sub;
    reg [1:0] haz_step;
    reg [5:0] move_count;
    reg [5:0] bombs_since;
    reg [1:0] prev_sel_sw;
    reg drop_pending;
    reg [25:0] fx_cnt;
    reg fx_commit;
    reg [1:0] cut_ret;
    reg [13:0] boost_tmp;
    reg [2:0]  nxt_g_tmp;
    integer i;
    reg [13:0] pop;
    reg [13:0] line_pts;
    reg sel_none;
    reg sel_used;
    reg defuse_now;

    // helpers / info card / auto play
    reg        info_ret;                 // after the info card: 0 = CHECK, 1 = REFILL
    reg [1:0]  sh_slot;                  // SHUFFLE scan: slot, shape tries, position
    reg [3:0]  sh_try;
    reg [5:0]  sh_pos;
    reg        sh_new;
    reg [5:0]  ham_target;
    reg [5:0]  ham_mprev;                 // mouse cell last cycle (hammer cursor follows mouse moves)
    reg [25:0] auto_cnt;
    reg [4:0]  auto_prev;
    reg        auto_armed;               // best placement chosen, place it on the next auto step
    reg        auto_resc;                // auto play show mode: a free SHUFFLE was given since the last placement
    reg        best_valid;
    reg [10:0] best_score;
    reg [1:0]  best_slot;
    reg [5:0]  best_pos;
    reg [10:0] cand_score;
    localparam [25:0] AUTO_STEP = AUTO_CYCLES;
    localparam [25:0] AUTO_LONG = AUTO_CYCLES * 4;
    wire auto_fire      = auto_on && (auto_cnt == AUTO_STEP - 26'd1);
    wire auto_fire_long = auto_on && (auto_cnt == AUTO_LONG - 26'd1);
    assign scan_active = (state == S_CHECK) || (state == S_SHUF) || (state == S_AUTO);

    wire [2:0] safe_start = (start_grade > 3'd4) ? 3'd4 : start_grade;
    wire has_ice = (|ice);

    // Mouse hitboxes (tray slots, 8x8 drop region, quiz submit)
    wire hit_slot0 = (mouse_y >= 10'd340 && mouse_y <= 10'd464 && mouse_x >= 10'd152 && mouse_x < 10'd264);
    wire hit_slot1 = (mouse_y >= 10'd340 && mouse_y <= 10'd464 && mouse_x >= 10'd264 && mouse_x < 10'd376);
    wire hit_slot2 = (mouse_y >= 10'd340 && mouse_y <= 10'd464 && mouse_x >= 10'd376 && mouse_x < 10'd488);
    wire hit_board_drop   = (mouse_x >= 10'd176 && mouse_x < 10'd464 && mouse_y >= 10'd48 && mouse_y < 10'd336);
    wire hit_board_strict = (mouse_x >= 10'd192 && mouse_x < 10'd448 && mouse_y >= 10'd64 && mouse_y < 10'd320);
    wire signed [10:0] raw_cx  = $signed({1'b0, mouse_x}) - 11'sd176 - $signed({4'd0, drag_w, 4'd0});
    wire signed [10:0] raw_cy  = $signed({1'b0, mouse_y}) - 11'sd48  - $signed({4'd0, drag_h, 4'd0});
    wire signed [10:0] grid_cx = raw_cx >>> 5;
    wire signed [10:0] grid_cy = raw_cy >>> 5;
    wire [2:0] snap_col = (grid_cx < 11'sd0) ? 3'd0 : (grid_cx > 11'sd7) ? 3'd7 : grid_cx[2:0];
    wire [2:0] snap_row = (grid_cy < 11'sd0) ? 3'd0 : (grid_cy > 11'sd7) ? 3'd7 : grid_cy[2:0];
    wire hit_quiz_btn = (mouse_x >= 10'd130 && mouse_x <= 10'd510 && mouse_y >= 10'd325 && mouse_y <= 10'd385);
    // Helper buttons in the STATUS panel (same boxes as in renderer.v)
    wire hit_btn_shuf = (mouse_y >= 10'd289 && mouse_y < 10'd313 && mouse_x >= 10'd24 && mouse_x < 10'd92);
    wire hit_btn_ham  = (mouse_y >= 10'd289 && mouse_y < 10'd313 && mouse_x >= 10'd96 && mouse_x < 10'd164);
    wire hit_ppeem    = (mouse_y >= 10'd380 && mouse_y < 10'd444 && mouse_x >= 10'd532 && mouse_x < 10'd596);
    wire want_rules   = rules_req || (mouse_left_press && hit_ppeem);
    wire want_shuf = shuffle_req || (mouse_left_press && hit_btn_shuf);
    wire want_ham  = hammer_req  || (mouse_left_press && hit_btn_ham);
    // board cell under the mouse (for the hammer)
    wire [9:0] m_bx = mouse_x - 10'd192;
    wire [9:0] m_by = mouse_y - 10'd64;
    wire [5:0] mouse_cell = {m_by[7:5], m_bx[7:5]};
    // cell the hammer would hit: the clicked cell, otherwise the keyboard/button cursor
    wire [5:0] ham_pick = (mouse_left_press && hit_board_strict) ? mouse_cell : {cursor_row, cursor_col};

    function [13:0] floor_of; input [2:0] g;
        begin
            case (g)
                3'd0: floor_of = 14'd0;
                3'd1: floor_of = 14'd150;
                3'd2: floor_of = 14'd400;
                3'd3: floor_of = 14'd750;
                3'd4: floor_of = 14'd1200;
                default: floor_of = 14'd0;
            endcase
        end
    endfunction

    // Tray refill draws small shapes more often (easier game, same rules): out of 32,
    // 1x1 / 1x2 / 2x1 / 2x2 / 1x3 / 3x1 x3 each, L / J / 1x4 / 4x1 x2 each, T / S / Z / 3x3 / plus / 2x3 x1 each
    function [3:0] easy_shape; input [4:0] r;
        begin
            case (r)
                5'd0: easy_shape = 4'd9;
                5'd1: easy_shape = 4'd10;
                5'd2: easy_shape = 4'd11;
                5'd3: easy_shape = 4'd0;
                5'd4: easy_shape = 4'd7;
                5'd5: easy_shape = 4'd8;
                5'd6: easy_shape = 4'd10;
                5'd7: easy_shape = 4'd11;
                5'd8: easy_shape = 4'd9;
                5'd9: easy_shape = 4'd0;
                5'd10: easy_shape = 4'd7;
                5'd11: easy_shape = 4'd8;
                5'd12: easy_shape = 4'd1;
                5'd13: easy_shape = 4'd2;
                5'd14: easy_shape = 4'd3;
                5'd15: easy_shape = 4'd4;
                5'd16: easy_shape = 4'd5;
                5'd17: easy_shape = 4'd12;
                5'd18: easy_shape = 4'd13;
                5'd19: easy_shape = 4'd0;
                5'd20: easy_shape = 4'd10;
                5'd21: easy_shape = 4'd11;
                5'd22: easy_shape = 4'd7;
                5'd23: easy_shape = 4'd8;
                5'd24: easy_shape = 4'd9;
                5'd25: easy_shape = 4'd15;
                5'd26: easy_shape = 4'd6;
                5'd27: easy_shape = 4'd14;
                5'd28: easy_shape = 4'd3;
                5'd29: easy_shape = 4'd4;
                5'd30: easy_shape = 4'd1;
                5'd31: easy_shape = 4'd2;
                default: easy_shape = 4'd9;
            endcase
        end
    endfunction

    function [2:0] grade_of_score; input [13:0] sc;
        begin
            if (sc >= 14'd1200) grade_of_score = 3'd4;
            else if (sc >= 14'd750) grade_of_score = 3'd3;
            else if (sc >= 14'd400) grade_of_score = 3'd2;
            else if (sc >= 14'd150) grade_of_score = 3'd1;
            else grade_of_score = 3'd0;
        end
    endfunction

    // placement_check scan position: S_SHUF walks one slot (sh_pos), CHECK/AUTO walk all 192
    always @(*) begin
        if (state == S_SHUF) begin
            check_slot = sh_slot;
            check_row  = sh_pos[5:3];
            check_col  = sh_pos[2:0];
        end else begin
            check_slot = check_cnt[7:6];
            check_row  = check_cnt[5:3];
            check_col  = check_cnt[2:0];
        end
    end

    always @(*) begin
        pop = 14'd0;
        for (i = 0; i < 64; i = i + 1) if (ghost_mask[i]) pop = pop + 14'd1;
        line_pts = {9'd0, n_clear} * {9'd0, n_clear} * 14'd10;
        sel_none = (sel_idx == 2'd3);
        sel_used = sel_none ? 1'b1 : slot_used[sel_idx];
        defuse_now = bomb_active && (n_clear != 5'd0) && clear_mask[bomb_pos];
        // auto play: most lines cleared, then bomb line, then biggest block, then lowest row
        cand_score = {((pred_n > 5'd7) ? 3'd7 : pred_n[2:0]), pred_bomb, pop[3:0], check_row};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_START;
            sub <= 1'b0;
            haz_step <= 2'd0;
            cursor_col <= 3'd0; cursor_row <= 3'd0;
            slot_used <= 3'd0; check_cnt <= 8'd0;
            move_count <= 6'd0; bombs_since <= 6'd0;
            sel_idx <= 2'd0; prev_sel_sw <= 2'd0;
            dragging <= 1'b0; drag_slot <= 2'd0; drop_pending <= 1'b0;
            quiz_clear <= 1'b0; quiz_click_submit <= 1'b0;
            place_en <= 0; clear_en <= 0; clear_mask_out <= 64'd0;
            melt_en <= 0; ice_set_en <= 0; explode_en <= 0; rotate_en <= 0;
            score_load_en <= 0; score_load_val <= 0;
            score_add_en <= 0; score_add_amt <= 0;
            score_sub_en <= 0; score_sub_amt <= 0;
            lvl_chk_en <= 0; lvl_demote_en <= 0;
            freeze_trigger <= 0; bomb_trigger <= 0; bomb_finish <= 0;
            bomb_move_pulse <= 0; quiz_start <= 0; lfsr_advance <= 0;
            move_load <= 0; move_en <= 0; ice_load <= 0; ice_en <= 0;
            rot_load <= 0; rot_en <= 0; start_load <= 0;
            tray0 <= 4'd0; tray1 <= 4'd1; tray2 <= 4'd2;
            final_grade <= 3'd0; place_color <= 3'd0;
            fx_mask <= 64'd0; fx_phase <= 5'd0; fx_cnt <= 26'd0; fx_commit <= 1'b0;
            cut_mode <= 2'd0; cut_old_grade <= 3'd0; cut_new_grade <= 3'd0;
            cut_old_score <= 14'd0; cut_new_score <= 14'd0; cut_ret <= 2'd0;
            sfx_move <= 0; sfx_place <= 0; sfx_clear <= 0; sfx_defuse <= 0;
            sfx_explode <= 0; sfx_quiz_ok <= 0; sfx_quiz_bad <= 0;
            sfx_promote <= 0; sfx_win <= 0; sfx_gameover <= 0;
            clear_custom <= 1'b0; shuf_cnt <= 2'd2; ham_cnt <= 2'd2;
            info_ret <= 1'b0; sh_slot <= 2'd0; sh_try <= 4'd0; sh_pos <= 6'd0; sh_new <= 1'b0;
            ham_target <= 6'd0; ham_mprev <= 6'd0; auto_cnt <= 26'd0; auto_prev <= S_START; auto_armed <= 1'b0; auto_resc <= 1'b0;
            best_valid <= 1'b0; best_score <= 11'd0; best_slot <= 2'd0; best_pos <= 6'd0;
        end else begin
            clear_custom <= 1'b0;
            // auto play step timer (restarts on every state change)
            auto_prev <= state;
            if (state != auto_prev || !auto_on || auto_fire_long) auto_cnt <= 26'd0;
            else auto_cnt <= auto_cnt + 26'd1;

            place_en <= 0; clear_en <= 0; clear_mask_out <= 64'd0;
            melt_en <= 0; ice_set_en <= 0; explode_en <= 0; rotate_en <= 0;
            score_load_en <= 0; score_load_val <= 0;
            score_add_en <= 0; score_add_amt <= 0;
            score_sub_en <= 0; score_sub_amt <= 0;
            lvl_chk_en <= 0; lvl_demote_en <= 0;
            freeze_trigger <= 0; bomb_trigger <= 0; bomb_finish <= 0;
            bomb_move_pulse <= 0; quiz_start <= 0; lfsr_advance <= 0;
            move_load <= 0; ice_load <= 0; rot_load <= 0; start_load <= 0;
            quiz_clear <= 0; quiz_click_submit <= 0;
            sfx_move <= 0; sfx_place <= 0; sfx_clear <= 0; sfx_defuse <= 0;
            sfx_explode <= 0; sfx_quiz_ok <= 0; sfx_quiz_bad <= 0;
            sfx_promote <= 0; sfx_win <= 0; sfx_gameover <= 0;

            if (sel_sw != prev_sel_sw) begin
                prev_sel_sw <= sel_sw;
                sel_idx     <= sel_sw;
                dragging    <= 1'b0;
                drop_pending <= 1'b0;
            end

            move_en <= (state == S_PLAY) && (grade >= 3'd1);
            ice_en  <= (state == S_PLAY) && has_ice;
            rot_en  <= (state == S_PLAY) && (grade == 3'd4);
            if (grade != 3'd4 && state == S_PLAY) rot_load <= 1'b1;

            case (state)
                S_START: begin
                    start_load <= 1'b1;
                    sub <= 1'b0;
                    dragging <= 1'b0;
                    drop_pending <= 1'b0;
                    if (pulse_c || mouse_left_press || auto_fire_long) begin
                        sel_idx <= sel_sw;
                        state <= S_INIT;
                    end
                end
                S_INIT: begin
                    if (!sub) begin
                        clear_en <= 1'b1; clear_custom <= 1'b1; clear_mask_out <= 64'hffffffffffffffff;
                        shuf_cnt <= 2'd2; ham_cnt <= 2'd2; auto_armed <= 1'b0;
                        score_load_en <= 1'b1; score_load_val <= floor_of(safe_start);
                        start_load <= 1'b1;
                        bomb_finish <= 1'b1;
                        slot_used <= 3'd0; check_cnt <= 8'd0;
                        move_count <= 6'd0; bombs_since <= 6'd0;
                        cursor_col <= 3'd0; cursor_row <= 3'd0;
                        dragging <= 1'b0; drop_pending <= 1'b0;
                        tray0 <= easy_shape(rand[4:0]); tray1 <= easy_shape(rand[9:5]); tray2 <= easy_shape(rand[14:10]);
                        lfsr_advance <= 1'b1;
                        final_grade <= safe_start;
                        move_load <= 1'b1; ice_load <= 1'b1; rot_load <= 1'b1;
                        sub <= 1'b1;
                    end else begin
                        sub <= 1'b0;
                        check_cnt <= 8'd0;
                        info_ret <= 1'b0;
                        // Starting above F (demo switch): explain that grade first
                        state <= (safe_start != 3'd0) ? S_INFO : S_CHECK;
                    end
                end
                S_PLAY: begin
                    sub <= 1'b0;
                    // Physical button cursor fallback
                    if (pulse_u && cursor_row > 3'd0) begin cursor_row <= cursor_row - 3'd1; sfx_move <= 1'b1; end
                    if (pulse_d && cursor_row < 3'd7) begin cursor_row <= cursor_row + 3'd1; sfx_move <= 1'b1; end
                    if (pulse_l && cursor_col > 3'd0) begin cursor_col <= cursor_col - 3'd1; sfx_move <= 1'b1; end
                    if (pulse_r && cursor_col < 3'd7) begin cursor_col <= cursor_col + 3'd1; sfx_move <= 1'b1; end

                    // Keyboard slot selection ('1'/'2'/'3' and Q/E/Tab cycle)
                    if (kbd_slot_set) begin
                        sel_idx <= kbd_slot_val; dragging <= 1'b0; sfx_move <= 1'b1;
                    end

                    // Primary mouse drag-and-drop, right-click & keyboard slot cycle
                    if (mouse_right_press && dragging) begin
                        dragging <= 1'b0;
                    end else if ((mouse_right_press && !dragging) || kbd_cycle_slot) begin
                        if (sel_idx == 2'd0) begin
                            if (!slot_used[1]) sel_idx <= 2'd1;
                            else if (!slot_used[2]) sel_idx <= 2'd2;
                        end else if (sel_idx == 2'd1) begin
                            if (!slot_used[2]) sel_idx <= 2'd2;
                            else if (!slot_used[0]) sel_idx <= 2'd0;
                        end else begin
                            if (!slot_used[0]) sel_idx <= 2'd0;
                            else if (!slot_used[1]) sel_idx <= 2'd1;
                            else if (!slot_used[2]) sel_idx <= 2'd2;
                        end
                        dragging <= 1'b0;
                        sfx_move <= 1'b1;
                    end else if (dragging) begin
                        if (hit_board_drop) begin
                            cursor_col <= snap_col;
                            cursor_row <= snap_row;
                        end
                        if (mouse_left_release || !mouse_btn_left) begin
                            dragging <= 1'b0;
                            if (hit_board_drop) begin
                                cursor_col <= snap_col;
                                cursor_row <= snap_row;
                                drop_pending <= 1'b1;
                            end
                        end
                    end else if (mouse_left_press) begin
                        if (hit_slot0 && !slot_used[0]) begin
                            sel_idx <= 2'd0; drag_slot <= 2'd0; dragging <= 1'b1; sfx_move <= 1'b1;
                        end else if (hit_slot1 && !slot_used[1]) begin
                            sel_idx <= 2'd1; drag_slot <= 2'd1; dragging <= 1'b1; sfx_move <= 1'b1;
                        end else if (hit_slot2 && !slot_used[2]) begin
                            sel_idx <= 2'd2; drag_slot <= 2'd2; dragging <= 1'b1; sfx_move <= 1'b1;
                        end else if (hit_board_strict && !sel_none && !sel_used) begin
                            cursor_col <= snap_col;
                            cursor_row <= snap_row;
                            drop_pending <= 1'b1;
                        end
                    end

                    if (drop_pending) begin
                        drop_pending <= 1'b0;
                        if (!sel_none && !sel_used && ghost_fits) state <= S_PLACE;
                    end else if (pulse_c && !sel_none && !sel_used && ghost_fits) begin
                        dragging <= 1'b0;
                        state <= S_PLACE;
                    end else if (want_shuf && shuf_cnt != 2'd0) begin
                        dragging <= 1'b0;
                        shuf_cnt <= shuf_cnt - 2'd1;
                        sh_slot <= 2'd0; sh_new <= 1'b1;
                        sfx_promote <= 1'b1;
                        state <= S_SHUF;
                    end else if (want_ham && ham_cnt != 2'd0) begin
                        dragging <= 1'b0;
                        sfx_move <= 1'b1;
                        ham_mprev <= mouse_cell;
                        state <= S_HAMMER;
                    end else if (want_rules && !dragging) begin
                        // rules card of this grade; the move / ice / rotation timers wait meanwhile
                        sfx_move <= 1'b1;
                        state <= S_RULES;
                    end else if (auto_fire && auto_armed) begin
                        // auto play: place the block chosen by S_AUTO (ghost was shown meanwhile)
                        auto_armed <= 1'b0;
                        dragging <= 1'b0;
                        if (!sel_none && !sel_used && ghost_fits) state <= S_PLACE;
                    end else if (auto_fire && !dragging) begin
                        check_cnt <= 8'd0;
                        best_valid <= 1'b0;
                        best_score <= 11'd0;
                        state <= S_AUTO;
                    end else if (move_zero && grade >= 3'd1) begin
                        dragging <= 1'b0;
                        state <= S_TIMEOUT;
                    end else if (ice_zero && has_ice) begin
                        dragging <= 1'b0;
                        state <= S_MELT;
                    end else if (rot_zero && grade == 3'd4) begin
                        dragging <= 1'b0;
                        state <= S_ROTATE;
                    end
                end
                S_PLACE: begin
                    auto_resc <= 1'b0;
                    if (!sub) begin
                        place_en <= 1'b1;
                        place_color <= sel_shape_color;
                        score_add_en <= 1'b1; score_add_amt <= pop;
                        slot_used[sel_idx] <= 1'b1;
                        bomb_move_pulse <= 1'b1;
                        move_count <= move_count + 6'd1;
                        if (!bomb_active) bombs_since <= bombs_since + 6'd1;
                        move_load <= 1'b1;
                        sfx_place <= 1'b1;
                        sub <= 1'b1;
                    end else begin
                        sub <= 1'b0;
                        state <= S_CLEAR;
                    end
                end
                S_CLEAR: begin
                    if (n_clear != 5'd0) begin
                        // helpers: 2+ lines in one move -> +1 SHUFFLE, bomb defused -> +1 HAMMER (max 3)
                        if (n_clear >= 5'd2 && shuf_cnt != 2'd3) shuf_cnt <= shuf_cnt + 2'd1;
                        if (defuse_now && ham_cnt != 2'd3) ham_cnt <= ham_cnt + 2'd1;
                        fx_mask <= clear_mask;
                        score_add_en <= 1'b1;
                        score_add_amt <= line_pts + (defuse_now ? 14'd50 : 14'd0);
                        if (defuse_now) sfx_defuse <= 1'b1;
                        else sfx_clear <= 1'b1;
                        fx_phase <= 5'd0;
                        fx_cnt <= 26'd0;
                        fx_commit <= 1'b0;
                        state <= S_CLEAR_FX;
                    end else begin
                        state <= S_BOMB;
                    end
                end
                S_CLEAR_FX: begin
                    if (!fx_commit) begin
                        if (fx_cnt + 26'd1 >= CLEAR_STEP) begin
                            fx_cnt <= 26'd0;
                            if (fx_phase == 5'd31) begin
                                clear_en <= 1'b1;
                                fx_commit <= 1'b1;
                            end else begin
                                fx_phase <= fx_phase + 5'd1;
                            end
                        end else begin
                            fx_cnt <= fx_cnt + 26'd1;
                        end
                    end else begin
                        fx_commit <= 1'b0;
                        fx_phase <= 5'd0;
                        fx_mask <= 64'd0;
                        state <= S_BOMB;
                    end
                end
                S_BOMB: begin
                    sub <= 1'b0;
                    if (bomb_active && (bomb_count == 4'd0)) state <= S_EXPLODE;
                    else state <= S_HAZARD;
                end
                S_EXPLODE: begin
                    if (!sub) begin
                        explode_en <= 1'b1;
                        bomb_finish <= 1'b1;
                        quiz_start <= 1'b1;
                        sfx_explode <= 1'b1;
                        sub <= 1'b1;
                    end else begin
                        sub <= 1'b0;
                        state <= S_QUIZ;
                    end
                end
                S_QUIZ: begin
                    if (!sub) begin
                        if ((mouse_left_press && hit_quiz_btn) || mouse_right_press || auto_fire_long)
                            quiz_click_submit <= 1'b1;
                        if (quiz_correct) begin
                            score_add_en <= 1'b1; score_add_amt <= 14'd30;
                            sfx_quiz_ok <= 1'b1;
                            sub <= 1'b1;
                        end else if (quiz_wrong || quiz_timeout) begin
                            nxt_g_tmp = (grade > 3'd0) ? (grade - 3'd1) : 3'd0;
                            cut_mode <= 2'd2;
                            cut_old_grade <= grade;
                            cut_new_grade <= nxt_g_tmp;
                            cut_old_score <= score;
                            cut_new_score <= floor_of(nxt_g_tmp);
                            fx_phase <= 5'd0;
                            fx_cnt <= 26'd0;
                            cut_ret <= 2'd2;
                            sfx_quiz_bad <= 1'b1;
                            state <= S_CUTSCENE;
                        end
                    end else begin
                        sub <= 1'b0;
                        state <= S_HAZARD;
                    end
                end
                S_HAZARD: begin
                    case (haz_step)
                        2'd0: begin
                            if ((grade == 3'd1 || grade == 3'd3 || grade == 3'd4) &&
                                move_count >= 6'd5 && !has_ice) begin
                                freeze_trigger <= 1'b1;
                                haz_step <= 2'd1;
                            end else begin
                                haz_step <= 2'd2;
                            end
                        end
                        2'd1: begin
                            if (freeze_done) begin
                                if (freeze_valid) begin
                                    ice_set_en <= 1'b1;
                                    ice_load <= 1'b1;
                                    move_count <= 6'd0;
                                end
                                haz_step <= 2'd2;
                            end
                        end
                        2'd2: begin
                            if (grade >= 3'd2 && !bomb_active && (grade == 3'd4 || bombs_since >= 6'd3)) begin
                                bomb_trigger <= 1'b1;
                                bombs_since <= 6'd0;
                            end
                            haz_step <= 2'd3;
                        end
                        default: begin
                            haz_step <= 2'd0;
                            sub <= 1'b0;
                            state <= S_LEVEL;
                        end
                    endcase
                end
                S_LEVEL: begin
                    if (!sub) begin
                        if (score >= 14'd2000) begin
                            final_grade <= 3'd4;
                            sfx_win <= 1'b1;
                            state <= S_WIN;
                        end else if (grade_of_score(score) > grade) begin
                            boost_tmp = (score + 14'd50 >= 14'd2000) ? 14'd1999 : (score + 14'd50);
                            cut_mode <= 2'd1;
                            cut_old_grade <= grade;
                            cut_new_grade <= grade_of_score(boost_tmp);
                            cut_old_score <= score;
                            cut_new_score <= boost_tmp;
                            fx_phase <= 5'd0;
                            fx_cnt <= 26'd0;
                            cut_ret <= (slot_used == 3'd7) ? 2'd1 : 2'd0;
                            lvl_chk_en <= 1'b1;
                            sfx_promote <= 1'b1;
                            state <= S_CUTSCENE;
                        end else begin
                            lvl_chk_en <= 1'b1;
                            sub <= 1'b1;
                        end
                    end else begin
                        sub <= 1'b0;
                        check_cnt <= 8'd0;
                        if (slot_used == 3'd7) state <= S_REFILL;
                        else state <= S_CHECK;
                    end
                end
                S_CUTSCENE: begin
                    // Apply score/grade shift right at mid-cutscene (power beam / club smash impact!)
                    if (fx_phase == 5'd16 && fx_cnt == 26'd0) begin
                        score_load_en <= 1'b1;
                        score_load_val <= cut_new_score;
                        if (cut_mode == 2'd2) lvl_demote_en <= 1'b1;
                    end else if (fx_phase == 5'd17 && fx_cnt == 26'd0 && cut_mode == 2'd1) begin
                        lvl_chk_en <= 1'b1;
                    end
                    if (fx_cnt + 26'd1 >= CUT_STEP) begin
                        fx_cnt <= 26'd0;
                        if (fx_phase == 5'd31) begin
                            fx_phase <= 5'd0;
                            cut_mode <= 2'd0;
                            check_cnt <= 8'd0;
                            if (cut_mode == 2'd1) begin
                                // promoted: show what is new at this grade first
                                info_ret <= (cut_ret == 2'd1);
                                state <= S_INFO;
                            end
                            else if (cut_ret == 2'd2) state <= S_HAZARD;
                            else if (cut_ret == 2'd1) state <= S_REFILL;
                            else state <= S_CHECK;
                        end else begin
                            fx_phase <= fx_phase + 5'd1;
                        end
                    end else begin
                        fx_cnt <= fx_cnt + 26'd1;
                    end
                end
                S_REFILL: begin
                    tray0 <= easy_shape(rand[4:0]); tray1 <= easy_shape(rand[9:5]); tray2 <= easy_shape(rand[14:10]);
                    lfsr_advance <= 1'b1;
                    slot_used <= 3'd0;
                    check_cnt <= 8'd0;
                    state <= S_CHECK;
                end
                S_CHECK: begin
                    if (check_cnt >= 8'd192) begin
                        if (shuf_cnt != 2'd0 || ham_cnt != 2'd0) begin
                            check_cnt <= 8'd0;
                            state <= S_STUCK;           // helpers left: let the player use one
                        end else if (auto_on && !auto_resc) begin
                            // auto play show mode (SW7): no GAME OVER, a free SHUFFLE instead (once per placement)
                            auto_resc <= 1'b1;
                            sh_slot <= 2'd0; sh_new <= 1'b1;
                            sfx_promote <= 1'b1;
                            state <= S_SHUF;
                        end else if (auto_on) begin
                            // show mode, the free SHUFFLE did not help (board almost full): erase the two middle rows
                            auto_resc <= 1'b0;
                            clear_en <= 1'b1; clear_custom <= 1'b1;
                            clear_mask_out <= AUTO_ERASE & ~(bomb_active ? (64'd1 << bomb_pos) : 64'd0);
                            sfx_explode <= 1'b1;
                            check_cnt <= 8'd0;
                        end else begin
                            final_grade <= grade;
                            sfx_gameover <= 1'b1;
                            state <= S_GAMEOVER;
                        end
                    end else if (check_slot < 2'd3 && !slot_used[check_slot] && ghost_fits) begin
                        check_cnt <= 8'd0;
                        state <= S_PLAY;
                    end else begin
                        check_cnt <= check_cnt + 8'd1;
                    end
                end
                S_TIMEOUT: begin
                    score_sub_en <= 1'b1; score_sub_amt <= 14'd20;
                    move_load <= 1'b1;
                    sfx_quiz_bad <= 1'b1;
                    state <= S_PLAY;
                end
                S_MELT: begin
                    if (!sub) begin
                        melt_en <= 1'b1;
                        ice_load <= 1'b1;
                        sub <= 1'b1;
                    end else begin
                        sub <= 1'b0;
                        state <= S_CLEAR;
                    end
                end
                S_ROTATE: begin
                    if (!sub) begin
                        rotate_en <= 1'b1;
                        rot_load <= 1'b1;
                        move_load <= 1'b1;
                        sfx_move <= 1'b1;
                        sub <= 1'b1;
                    end else begin
                        sub <= 1'b0;
                        check_cnt <= 8'd0;
                        state <= S_CHECK;
                    end
                end
                S_GAMEOVER, S_WIN: begin
                    if (pulse_c || mouse_left_press || auto_fire_long) state <= S_START;
                end
                S_RULES: begin
                    if (pulse_c || mouse_left_press || rules_req || auto_fire_long) state <= S_PLAY;
                end
                S_INFO: begin
                    if (pulse_c || mouse_left_press || auto_fire_long) begin
                        check_cnt <= 8'd0;
                        state <= info_ret ? S_REFILL : S_CHECK;
                    end
                end
                S_SHUF: begin
                    // For each unused slot: start from a random shape and step to the next shape
                    // until placement_check finds a position where it fits (at most 16 shapes x 64).
                    if (sh_slot == 2'd3) begin
                        check_cnt <= 8'd0;
                        state <= S_CHECK;
                    end else if (slot_used[sh_slot]) begin
                        sh_slot <= sh_slot + 2'd1;
                        sh_new <= 1'b1;
                    end else if (sh_new) begin
                        // random start shape, never the one the slot already has
                        case (sh_slot)
                            2'd0: tray0 <= (rand[3:0] == tray0) ? rand[3:0] + 4'd1 : rand[3:0];
                            2'd1: tray1 <= (rand[3:0] == tray1) ? rand[3:0] + 4'd1 : rand[3:0];
                            default: tray2 <= (rand[3:0] == tray2) ? rand[3:0] + 4'd1 : rand[3:0];
                        endcase
                        lfsr_advance <= 1'b1;
                        sh_try <= 4'd0;
                        sh_pos <= 6'd0;
                        sh_new <= 1'b0;
                    end else if (ghost_fits) begin
                        sh_slot <= sh_slot + 2'd1;
                        sh_new <= 1'b1;
                    end else if (sh_pos != 6'd63) begin
                        sh_pos <= sh_pos + 6'd1;
                    end else if (sh_try == 4'd15) begin
                        sh_slot <= sh_slot + 2'd1;     // nothing fits at all: keep it
                        sh_new <= 1'b1;
                    end else begin
                        case (sh_slot)
                            2'd0: tray0 <= tray0 + 4'd1;
                            2'd1: tray1 <= tray1 + 4'd1;
                            default: tray2 <= tray2 + 4'd1;
                        endcase
                        sh_try <= sh_try + 4'd1;
                        sh_pos <= 6'd0;
                    end
                end
                S_HAMMER: begin
                    // follow the mouse only when it moves to another cell, so the
                    // buttons / arrow keys still work when no mouse is plugged in
                    ham_mprev <= mouse_cell;
                    if (hit_board_strict && mouse_cell != ham_mprev) begin
                        cursor_col <= mouse_cell[2:0];
                        cursor_row <= mouse_cell[5:3];
                    end
                    if (pulse_u && cursor_row > 3'd0) cursor_row <= cursor_row - 3'd1;
                    if (pulse_d && cursor_row < 3'd7) cursor_row <= cursor_row + 3'd1;
                    if (pulse_l && cursor_col > 3'd0) cursor_col <= cursor_col - 3'd1;
                    if (pulse_r && cursor_col < 3'd7) cursor_col <= cursor_col + 3'd1;
                    if (mouse_right_press || want_ham) begin
                        check_cnt <= 8'd0;              // cancel
                        state <= S_CHECK;
                    end else if (pulse_c || (mouse_left_press && hit_board_strict)) begin
                        if (occupied[ham_pick] && !(bomb_active && bomb_pos == ham_pick)) begin
                            ham_target <= ham_pick;
                            sub <= 1'b0;
                            state <= S_SMASH;
                        end else begin
                            sfx_quiz_bad <= 1'b1;       // empty cell or the bomb: not allowed
                        end
                    end
                end
                S_SMASH: begin
                    if (!sub) begin
                        clear_en <= 1'b1;
                        clear_custom <= 1'b1;
                        clear_mask_out <= 64'd1 << ham_target;
                        ham_cnt <= ham_cnt - 2'd1;
                        sfx_explode <= 1'b1;
                        sub <= 1'b1;
                    end else begin
                        sub <= 1'b0;
                        check_cnt <= 8'd0;
                        state <= S_CHECK;
                    end
                end
                S_STUCK: begin
                    if ((want_shuf || (auto_fire_long && shuf_cnt != 2'd0)) && shuf_cnt != 2'd0) begin
                        shuf_cnt <= shuf_cnt - 2'd1;
                        sh_slot <= 2'd0; sh_new <= 1'b1;
                        sfx_promote <= 1'b1;
                        state <= S_SHUF;
                    end else if (want_ham && ham_cnt != 2'd0) begin
                        ham_mprev <= mouse_cell;
                        state <= S_HAMMER;
                    end else if (auto_fire_long && !auto_resc) begin
                        // auto play show mode: only a HAMMER left, take a free SHUFFLE instead of giving up
                        auto_resc <= 1'b1;
                        sh_slot <= 2'd0; sh_new <= 1'b1;
                        sfx_promote <= 1'b1;
                        state <= S_SHUF;
                    end else if (auto_fire_long) begin
                        // show mode, only a HAMMER left and the free SHUFFLE did not help: erase the two
                        // middle rows instead of giving up (auto play never ends in GAME OVER)
                        auto_resc <= 1'b0;
                        clear_en <= 1'b1; clear_custom <= 1'b1;
                        clear_mask_out <= AUTO_ERASE & ~(bomb_active ? (64'd1 << bomb_pos) : 64'd0);
                        sfx_explode <= 1'b1;
                        check_cnt <= 8'd0;
                        state <= S_CHECK;
                    end
                end
                S_AUTO: begin
                    if (check_cnt >= 8'd192) begin
                        check_cnt <= 8'd0;
                        if (best_valid) begin
                            sel_idx <= best_slot;
                            cursor_row <= best_pos[5:3];
                            cursor_col <= best_pos[2:0];
                            auto_armed <= 1'b1;
                        end
                        state <= S_PLAY;
                    end else begin
                        if (check_slot < 2'd3 && !slot_used[check_slot] && ghost_fits &&
                            (!best_valid || cand_score > best_score)) begin
                            best_valid <= 1'b1;
                            best_score <= cand_score;
                            best_slot <= check_slot;
                            best_pos <= {check_row, check_col};
                        end
                        check_cnt <= check_cnt + 8'd1;
                    end
                end
                default: state <= S_START;
            endcase

            // Demo cheat switch jump (SW[15:11]): instant jump to grade F..A from any active screen
            if (demo_jump && state != S_START && state != S_INIT) begin
                state        <= S_INIT;
                sub          <= 1'b0;
                haz_step     <= 2'd0;
                dragging     <= 1'b0;
                drop_pending <= 1'b0;
                fx_phase     <= 5'd0;
                fx_cnt       <= 26'd0;
                fx_commit    <= 1'b0;
                fx_mask      <= 64'd0;
                cut_mode     <= 2'd0;
                quiz_clear   <= 1'b1;
                start_load   <= 1'b1;
                sfx_promote  <= 1'b1;
                auto_armed   <= 1'b0;
            end
        end
    end
endmodule
