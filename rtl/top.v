module top (
    input  wire CLK100MHZ,
    input  wire CPU_RESETN,
    input  wire BTNU,
    input  wire BTND,
    input  wire BTNL,
    input  wire BTNR,
    input  wire BTNC,
    input  wire [15:0] SW,
    inout  wire PS2_CLK,
    inout  wire PS2_DATA,
    output wire [3:0] VGA_R,
    output wire [3:0] VGA_G,
    output wire [3:0] VGA_B,
    output wire VGA_HS,
    output wire VGA_VS,
    output wire [7:0] AN,
    output wire CA, CB, CC, CD, CE, CF, CG, DP,
    output wire [15:0] LED,
    output wire LED16_R,
    output wire LED16_G,
    output wire LED16_B,
    output wire AUD_PWM,
    output wire AUD_SD
);
    wire clk;
    wire locked;

    // 25 MHz MMCM clock stays running continuously so VGA never drops sync on reset
    clk_gen u_clk(.clk_in(CLK100MHZ), .rst_n(CPU_RESETN), .clk_out(clk), .locked(locked));

    // Synchronize switches & external reset onto 25 MHz domain
    reg [15:0] sw_s0 = 16'd0, sw_s1 = 16'd0;
    reg [2:0]  vga_rst_sr = 3'b000;
    reg [2:0]  game_rst_sr = 3'b000;
    wire raw_game_rst_n = CPU_RESETN & locked;

    always @(posedge clk or negedge locked) begin
        if (!locked) begin
            vga_rst_sr <= 3'b000;
        end else begin
            vga_rst_sr <= {vga_rst_sr[1:0], 1'b1};
        end
    end

    always @(posedge clk or negedge raw_game_rst_n) begin
        if (!raw_game_rst_n) begin
            game_rst_sr <= 3'b000;
        end else begin
            game_rst_sr <= {game_rst_sr[1:0], 1'b1};
        end
    end

    wire vga_rst_n = vga_rst_sr[2];
    wire rst_n     = game_rst_sr[2];

    always @(posedge clk or negedge vga_rst_n) begin
        if (!vga_rst_n) begin
            sw_s0 <= 16'd0;
            sw_s1 <= 16'd0;
        end else begin
            sw_s0 <= SW;
            sw_s1 <= sw_s0;
        end
    end

    wire [4:0] gc_state;
    wire [2:0] gc_cursor_col, gc_cursor_row, gc_check_col, gc_check_row, gc_final_grade;
    wire [1:0] gc_sel_idx, gc_check_slot;
    wire [2:0] gc_slot_used, gc_place_color;
    wire gc_place_en, gc_clear_en, gc_melt_en, gc_ice_set_en, gc_explode_en, gc_rotate_en;
    wire [63:0] gc_clear_mask_out;
    wire gc_score_load_en, gc_score_add_en, gc_score_sub_en, gc_lvl_chk_en, gc_lvl_demote_en;
    wire [13:0] gc_score_load_val, gc_score_add_amt, gc_score_sub_amt;
    wire gc_freeze_trigger, gc_bomb_trigger, gc_bomb_finish, gc_bomb_move_pulse, gc_quiz_start, gc_lfsr_advance;
    wire gc_move_load, gc_move_en, gc_ice_load, gc_ice_en, gc_rot_load, gc_rot_en, gc_start_load;
    wire gc_dragging, gc_quiz_clear, gc_quiz_click_submit;
    wire [1:0] gc_drag_slot;
    wire [3:0] gc_tray0, gc_tray1, gc_tray2;
    wire [63:0] gc_fx_mask, pred_clear_mask;
    wire gc_scan_active, gc_clear_custom;
    wire [1:0] gc_shuf_cnt, gc_ham_cnt;
    wire [4:0] pred_n;
    wire [63:0] ice2;
    wire [4:0]  gc_fx_phase;
    wire [1:0]  gc_cut_mode;
    wire [2:0]  gc_cut_old_grade, gc_cut_new_grade;
    wire [13:0] gc_cut_old_score, gc_cut_new_score;
    wire sfx_move, sfx_place, sfx_clear, sfx_defuse, sfx_explode;
    wire sfx_quiz_ok, sfx_quiz_bad, sfx_promote, sfx_win, sfx_gameover;

    // Demo cheat switches SW[15:11] -> F(15), D(14), C(13), B(12), A(11)
    reg [4:0] demo_sw_prev = 5'd0;
    reg [2:0] demo_grade_reg = 3'd0;
    reg       demo_jump = 1'b0;
    wire [4:0] demo_sw_rise = sw_s1[15:11] & ~demo_sw_prev;
    wire [2:0] demo_prio = sw_s1[15] ? 3'd0 :
                           sw_s1[14] ? 3'd1 :
                           sw_s1[13] ? 3'd2 :
                           sw_s1[12] ? 3'd3 :
                           sw_s1[11] ? 3'd4 : 3'd0;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            demo_sw_prev   <= 5'd0;
            demo_grade_reg <= 3'd0;
            demo_jump      <= 1'b0;
        end else begin
            demo_sw_prev <= sw_s1[15:11];
            demo_jump    <= 1'b0;
            if (demo_sw_rise != 5'd0) begin
                demo_jump <= 1'b1;
                if      (demo_sw_rise[4]) demo_grade_reg <= 3'd0;
                else if (demo_sw_rise[3]) demo_grade_reg <= 3'd1;
                else if (demo_sw_rise[2]) demo_grade_reg <= 3'd2;
                else if (demo_sw_rise[1]) demo_grade_reg <= 3'd3;
                else                      demo_grade_reg <= 3'd4;
            end else if (sw_s1[15:11] == 5'd0) begin
                demo_grade_reg <= 3'd0;
            end else if (!sw_s1[5'd15 - {2'd0, demo_grade_reg}]) begin
                demo_grade_reg <= demo_prio;
            end
        end
    end

    wire [1:0] hid_mode;
    wire mouse_active, kbd_active, rx_activity;
    wire [3:0] hid_dbg_st, hid_dbg_cnt;
    wire [7:0] hid_dbg_rx;
    wire [1:0] hid_dbg_lines;
    wire [9:0] mouse_x, mouse_y;
    wire mouse_btn_left, mouse_btn_right;
    wire mouse_left_press, mouse_left_release, mouse_right_press;
    wire kbd_up, kbd_down, kbd_left, kbd_right, kbd_confirm;
    wire kbd_slot_set, kbd_cycle_slot;
    wire [1:0] kbd_slot_val;
    wire [3:0] kbd_quiz_toggle;
    wire kbd_shuffle, kbd_hammer;

    ps2_hid u_hid(
        .clk(clk), .rst_n(rst_n),
        .ps2_clk(PS2_CLK), .ps2_data(PS2_DATA),
        .dev_mode(hid_mode), .mouse_active(mouse_active), .kbd_active(kbd_active),
        .rx_activity(rx_activity),
        .dbg_mgr_st(hid_dbg_st), .dbg_last_rx(hid_dbg_rx),
        .dbg_rx_cnt(hid_dbg_cnt), .dbg_lines(hid_dbg_lines),
        .mouse_x(mouse_x), .mouse_y(mouse_y),
        .btn_left(mouse_btn_left), .btn_right(mouse_btn_right),
        .left_press(mouse_left_press), .left_release(mouse_left_release),
        .right_press(mouse_right_press),
        .kbd_up(kbd_up), .kbd_down(kbd_down), .kbd_left(kbd_left), .kbd_right(kbd_right),
        .kbd_confirm(kbd_confirm), .kbd_slot_set(kbd_slot_set), .kbd_slot_val(kbd_slot_val),
        .kbd_cycle_slot(kbd_cycle_slot), .kbd_quiz_toggle(kbd_quiz_toggle),
        .kbd_shuffle(kbd_shuffle), .kbd_hammer(kbd_hammer)
    );

    // Helpers and auto play: SW9 = SHUFFLE, SW8 = HAMMER (on the rising edge), SW7 = auto play
    reg [1:0] help_sw_prev = 2'b00;
    reg       rules_sw_prev = 1'b0;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin help_sw_prev <= 2'b00; rules_sw_prev <= 1'b0; end
        else begin help_sw_prev <= sw_s1[9:8]; rules_sw_prev <= sw_s1[6]; end
    end
    wire shuffle_req = (sw_s1[9] & ~help_sw_prev[1]) | kbd_shuffle;
    wire hammer_req  = (sw_s1[8] & ~help_sw_prev[0]) | kbd_hammer;
    wire rules_req   = sw_s1[6] ^ rules_sw_prev;     // SW6 flipped either way: open / close the rules card

    // Tray slot by switch: flip SW1 / SW2 / SW3 (either way) = SLOT 1 / 2 / 3 (slot index 0 / 1 / 2).
    // Ignored while the quiz is open (SW3..SW0 are the answer bits there).
    reg  [2:0] slot_sw_prev = 3'b000;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) slot_sw_prev <= 3'b000;
        else slot_sw_prev <= sw_s1[3:1];
    end
    wire [2:0] slot_sw_edge = (sw_s1[3:1] ^ slot_sw_prev) & {3{gc_state != 5'd6}};
    wire       sw_slot_set  = |slot_sw_edge;
    wire [1:0] sw_slot_val  = slot_sw_edge[0] ? 2'd0 : slot_sw_edge[1] ? 2'd1 : 2'd2;
    wire auto_on     = sw_s1[7];

    reg [20:0] hid_rx_flash = 21'd0;
    always @(posedge clk or negedge vga_rst_n) begin
        if (!vga_rst_n) hid_rx_flash <= 21'd0;
        else if (rx_activity) hid_rx_flash <= 21'd1250000; // 50 ms visible pulse per byte
        else if (hid_rx_flash != 21'd0) hid_rx_flash <= hid_rx_flash - 21'd1;
    end

    wire [4:0] pulse;
    wire tick;
    wire hs, vs, video_on;
    wire [9:0] vx, vy;
    wire [15:0] rnd;
    wire [13:0] score;
    wire [2:0] grade;
    wire [13:0] floor_score;
    wire move_en_lvl, ice_en_lvl, bomb_en_lvl;
    wire [7:0] move_val, ice_val, rot_val;
    wire [63:0] occupied, ice;
    wire [191:0] cell_color;
    wire [63:0] line_mask;
    wire [4:0] n_clear;
    wire ice_blocking;
    wire [24:0] tray_mask0, tray_mask1, tray_mask2;
    wire [2:0] tray_col0, tray_col1, tray_col2;
    wire [2:0] tray_w0, tray_w1, tray_w2;
    wire [2:0] tray_h0, tray_h1, tray_h2;
    wire [24:0] pc_mask;
    wire [2:0]  pc_color;
    wire [63:0] ghost_mask;
    wire ghost_fits;
    wire [63:0] freeze_mask;
    wire freeze_valid, freeze_done;
    wire bomb_active, bomb_defused, bomb_exploded;
    wire [5:0] bomb_pos;
    wire [3:0] bomb_count;
    wire quiz_active, quiz_correct, quiz_wrong, quiz_timeout;
    wire [3:0] qa, qb, qresult;
    wire [1:0] qop;
    wire [6:0] quiz_time;
    wire seg_ca, seg_cb, seg_cc, seg_cd, seg_ce, seg_cf, seg_cg, seg_dp;

    input_conditioner #(.DEBOUNCE_CYCLES(250000)) u_in (
        .clk(clk), .rst_n(rst_n),
        .btn({BTNC, BTNR, BTND, BTNL, BTNU}),
        .pulse(pulse)
    );
    tick_gen #(.TICK_CYCLES(25000000)) u_tick(.clk(clk), .rst_n(rst_n), .tick(tick));

    vga_sync u_vga(.clk(clk), .rst_n(vga_rst_n), .hs(hs), .vs(vs), .video_on(video_on), .x(vx), .y(vy));

    // Free-run LFSR during idle/play so human reaction timing produces true randomness
    wire lfsr_run = gc_lfsr_advance || (gc_state == 5'd13) || (gc_state == 5'd1);
    lfsr16 u_lfsr(.clk(clk), .rst_n(vga_rst_n), .advance(lfsr_run), .seed(16'hACE1), .q(rnd));

    level_ctrl u_level(
        .clk(clk), .rst_n(rst_n), .chk_en(gc_lvl_chk_en), .demote_en(gc_lvl_demote_en),
        .start_load(gc_start_load), .start_grade(demo_grade_reg), .score(score),
        .grade(grade), .floor(floor_score), .move_en(move_en_lvl), .ice_en(ice_en_lvl), .bomb_en(bomb_en_lvl)
    );

    score_unit u_score(
        .clk(clk), .rst_n(rst_n), .floor(floor_score),
        .load_en(gc_score_load_en), .load_val(gc_score_load_val),
        .add_en(gc_score_add_en), .add_amt(gc_score_add_amt),
        .sub_en(gc_score_sub_en), .sub_amt(gc_score_sub_amt),
        .score(score)
    );

    wire move_zero, ice_zero, rot_zero;
    sec_timer #(.START(20)) u_movetimer(
        .clk(clk), .rst_n(rst_n), .load(gc_move_load), .en(gc_move_en), .tick(tick),
        .zero(move_zero), .value(move_val)
    );
    sec_timer #(.START(40)) u_icetimer(
        .clk(clk), .rst_n(rst_n), .load(gc_ice_load), .en(gc_ice_en), .tick(tick),
        .zero(ice_zero), .value(ice_val)
    );
    sec_timer #(.START(40)) u_rottimer(
        .clk(clk), .rst_n(rst_n), .load(gc_rot_load), .en(gc_rot_en), .tick(tick),
        .zero(rot_zero), .value(rot_val)
    );

    line_clear u_lc(
        .occupied(occupied), .ice(ice),
        .clear_mask(line_mask), .n(n_clear), .blocked_by_ice(ice_blocking)
    );

    line_clear u_pred_lc(
        .occupied(occupied | (ghost_fits ? ghost_mask : 64'd0)), .ice(ice),
        .clear_mask(pred_clear_mask), .n(pred_n), .blocked_by_ice()
    );
    wire pred_bomb = bomb_active && pred_clear_mask[bomb_pos];

    // new game / hammer use the controller's own mask and remove cells completely
    wire [63:0] board_clear_mask = gc_clear_custom ? gc_clear_mask_out : line_mask;
    // Ice 2 (thick ice) is not used any more: all 3 cells picked by freeze_ctrl are normal ice.
    // board_reg keeps its ice2 input (tied to 0 here, tb_ice2 still tests it on its own).
    wire [63:0] ice1_set = freeze_mask;
    wire [63:0] ice2_set = 64'd0;
    board_reg u_board(
        .clk(clk), .rst_n(rst_n),
        .place_en(gc_place_en), .place_mask(ghost_mask), .place_color(gc_place_color),
        .clear_en(gc_clear_en), .clear_mask(board_clear_mask), .clear_force(gc_clear_custom),
        .melt_en(gc_melt_en), .ice_set_en(gc_ice_set_en), .ice_mask(ice1_set), .ice2_mask(ice2_set),
        .explode_en(gc_explode_en), .explode_row(bomb_pos[5:3]), .explode_col(bomb_pos[2:0]),
        .rotate_en(gc_rotate_en),
        .occupied(occupied), .color(cell_color), .ice(ice), .ice2(ice2)
    );

    shape_rom u_s0(.idx(gc_tray0), .mask(tray_mask0), .color(tray_col0), .width(tray_w0), .height(tray_h0));
    shape_rom u_s1(.idx(gc_tray1), .mask(tray_mask1), .color(tray_col1), .width(tray_w1), .height(tray_h1));
    shape_rom u_s2(.idx(gc_tray2), .mask(tray_mask2), .color(tray_col2), .width(tray_w2), .height(tray_h2));

    wire [1:0] pc_sel = gc_scan_active ? gc_check_slot : gc_sel_idx;
    wire [2:0] pc_col = gc_scan_active ? gc_check_col : gc_cursor_col;
    wire [2:0] pc_row = gc_scan_active ? gc_check_row : gc_cursor_row;
    wire [3:0] pc_idx = (pc_sel == 2'd0) ? gc_tray0 : (pc_sel == 2'd1) ? gc_tray1 : gc_tray2;
    wire [2:0]  pc_w, pc_h;
    shape_rom u_sel(.idx(pc_idx), .mask(pc_mask), .color(pc_color), .width(pc_w), .height(pc_h));
    placement_check u_pc(
        .shape_mask(pc_mask), .cursor_col(pc_col), .cursor_row(pc_row),
        .occupied(occupied), .placed_mask(ghost_mask), .fits(ghost_fits)
    );

    freeze_ctrl u_freeze(
        .clk(clk), .rst_n(rst_n), .trigger(gc_freeze_trigger),
        .occupied(occupied), .rand(rnd), .ice_mask(freeze_mask), .valid(freeze_valid), .done(freeze_done)
    );

    bomb_ctrl u_bomb(
        .clk(clk), .rst_n(rst_n), .trigger(gc_bomb_trigger), .finish(gc_bomb_finish),
        .rotate_en(gc_rotate_en),
        .occupied(occupied), .rand(rnd), .move_pulse(gc_bomb_move_pulse),
        .clear_mask(line_mask), .clear_valid(gc_clear_en && (n_clear != 5'd0)),
        .active(bomb_active), .pos(bomb_pos), .count(bomb_count),
        .defused(bomb_defused), .exploded(bomb_exploded)
    );

    reg [3:0] quiz_mouse_xor = 4'd0;
    wire [1:0] quiz_sw_col = (mouse_x < 10'd288) ? 2'd0 : (mouse_x < 10'd320) ? 2'd1 : (mouse_x < 10'd352) ? 2'd2 : 2'd3;
    wire hit_quiz_sw = (gc_state == 5'd6) && mouse_left_press &&
                       (mouse_y >= 10'd210 && mouse_y <= 10'd265 && mouse_x >= 10'd256 && mouse_x < 10'd384);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) quiz_mouse_xor <= 4'd0;
        else if (gc_quiz_start || gc_quiz_clear) quiz_mouse_xor <= 4'd0;
        else begin
            if (hit_quiz_sw)
                quiz_mouse_xor[2'd3 - quiz_sw_col] <= ~quiz_mouse_xor[2'd3 - quiz_sw_col];
            else if (gc_state == 5'd6 && (kbd_quiz_toggle != 4'd0))
                quiz_mouse_xor <= quiz_mouse_xor ^ kbd_quiz_toggle;
        end
    end
    // auto play answers the quiz correctly
    wire [3:0] eff_qans = auto_on ? qresult : (sw_s1[3:0] ^ quiz_mouse_xor);

    wire eff_u = pulse[0] | kbd_up;
    wire eff_l = pulse[1] | kbd_left;
    wire eff_d = pulse[2] | kbd_down;
    wire eff_r = pulse[3] | kbd_right;
    wire eff_c = pulse[4] | kbd_confirm;

    quiz_gen #(.QUIZ_SEC(15)) u_quiz(
        .clk(clk), .rst_n(rst_n), .start(gc_quiz_start), .clear(gc_quiz_clear),
        .submit((eff_c || gc_quiz_click_submit) && (gc_state == 5'd6)), .tick(tick), .rand(rnd), .ans(eff_qans),
        .active(quiz_active), .a(qa), .b(qb), .op(qop), .result(qresult),
        .time_left(quiz_time), .correct(quiz_correct), .wrong(quiz_wrong), .timeout(quiz_timeout)
    );

    game_ctrl #(
        .CLEAR_FX_CYCLES(11_000_000),
        .CUTSCENE_CYCLES(55_000_000),
        .AUTO_CYCLES(12_500_000)
    ) u_gc(
        .clk(clk), .rst_n(rst_n), .tick(tick),
        .pulse_u(eff_u), .pulse_d(eff_d), .pulse_l(eff_l), .pulse_r(eff_r), .pulse_c(eff_c),
        .sel_sw(2'd0), .ans_sw(eff_qans), .start_grade(demo_grade_reg), .demo_jump(demo_jump),
        .mouse_x(mouse_x), .mouse_y(mouse_y), .mouse_btn_left(mouse_btn_left),
        .mouse_left_press(mouse_left_press), .mouse_left_release(mouse_left_release),
        .mouse_right_press(mouse_right_press),
        .kbd_slot_set(kbd_slot_set | sw_slot_set), .kbd_slot_val(kbd_slot_set ? kbd_slot_val : sw_slot_val), .kbd_cycle_slot(kbd_cycle_slot),
        .drag_w(pc_w), .drag_h(pc_h),
        .ghost_mask(ghost_mask), .ghost_fits(ghost_fits), .sel_shape_color(pc_color),
        .clear_mask(line_mask), .n_clear(n_clear), .occupied(occupied), .ice(ice),
        .freeze_mask(freeze_mask), .freeze_valid(freeze_valid), .freeze_done(freeze_done),
        .bomb_active(bomb_active), .bomb_pos(bomb_pos), .bomb_count(bomb_count),
        .bomb_defused(bomb_defused), .bomb_exploded(bomb_exploded),
        .quiz_correct(quiz_correct), .quiz_wrong(quiz_wrong), .quiz_timeout(quiz_timeout),
        .move_zero(move_zero), .ice_zero(ice_zero), .rot_zero(rot_zero),
        .score(score), .grade(grade), .rand(rnd),
        .shuffle_req(shuffle_req), .hammer_req(hammer_req), .rules_req(rules_req), .auto_on(auto_on),
        .pred_n(pred_n), .pred_bomb(pred_bomb),
        .scan_active(gc_scan_active), .clear_custom(gc_clear_custom),
        .shuf_cnt(gc_shuf_cnt), .ham_cnt(gc_ham_cnt),
        .state(gc_state), .cursor_col(gc_cursor_col), .cursor_row(gc_cursor_row),
        .slot_used(gc_slot_used), .sel_idx(gc_sel_idx),
        .dragging(gc_dragging), .drag_slot(gc_drag_slot),
        .quiz_clear(gc_quiz_clear), .quiz_click_submit(gc_quiz_click_submit),
        .place_en(gc_place_en), .place_color(gc_place_color),
        .clear_en(gc_clear_en), .clear_mask_out(gc_clear_mask_out),
        .melt_en(gc_melt_en), .ice_set_en(gc_ice_set_en), .explode_en(gc_explode_en), .rotate_en(gc_rotate_en),
        .score_load_en(gc_score_load_en), .score_load_val(gc_score_load_val),
        .score_add_en(gc_score_add_en), .score_add_amt(gc_score_add_amt),
        .score_sub_en(gc_score_sub_en), .score_sub_amt(gc_score_sub_amt),
        .lvl_chk_en(gc_lvl_chk_en), .lvl_demote_en(gc_lvl_demote_en),
        .freeze_trigger(gc_freeze_trigger), .bomb_trigger(gc_bomb_trigger),
        .bomb_finish(gc_bomb_finish), .bomb_move_pulse(gc_bomb_move_pulse),
        .quiz_start(gc_quiz_start), .lfsr_advance(gc_lfsr_advance),
        .move_load(gc_move_load), .move_en(gc_move_en),
        .ice_load(gc_ice_load), .ice_en(gc_ice_en),
        .rot_load(gc_rot_load), .rot_en(gc_rot_en),
        .start_load(gc_start_load),
        .tray0(gc_tray0), .tray1(gc_tray1), .tray2(gc_tray2),
        .final_grade(gc_final_grade), .check_col(gc_check_col), .check_row(gc_check_row),
        .check_slot(gc_check_slot),
        .fx_mask(gc_fx_mask), .fx_phase(gc_fx_phase), .cut_mode(gc_cut_mode),
        .cut_old_grade(gc_cut_old_grade), .cut_new_grade(gc_cut_new_grade),
        .cut_old_score(gc_cut_old_score), .cut_new_score(gc_cut_new_score),
        .sfx_move(sfx_move), .sfx_place(sfx_place), .sfx_clear(sfx_clear), .sfx_defuse(sfx_defuse),
        .sfx_explode(sfx_explode), .sfx_quiz_ok(sfx_quiz_ok), .sfx_quiz_bad(sfx_quiz_bad),
        .sfx_promote(sfx_promote), .sfx_win(sfx_win), .sfx_gameover(sfx_gameover)
    );

    reg [24:0] blink = 25'd0;
    always @(posedge clk or negedge vga_rst_n) begin
        if (!vga_rst_n) blink <= 25'd0;
        else blink <= blink + 25'd1;
    end

    renderer u_render(
        .clk(clk), .rst_n(vga_rst_n), .x(vx), .y(vy), .hs_in(hs), .vs_in(vs), .video_on(video_on),
        .screen(gc_state), .anim_cnt(blink[24:19]),
        .occupied(occupied), .color(cell_color), .ice(ice), .ice2(ice2),
        .shuf_cnt(gc_shuf_cnt), .ham_cnt(gc_ham_cnt), .auto_on(auto_on),
        .ghost_mask(ghost_mask), .ghost_fits(ghost_fits), .ice_blocking(ice_blocking),
        .bomb_active(bomb_active), .bomb_pos(bomb_pos), .bomb_count(bomb_count),
        .sel_sw(gc_sel_idx), .slot_used(gc_slot_used),
        .cursor_col(gc_cursor_col), .cursor_row(gc_cursor_row),
        .tray_mask0(tray_mask0), .tray_mask1(tray_mask1), .tray_mask2(tray_mask2),
        .tray_color0(tray_col0), .tray_color1(tray_col1), .tray_color2(tray_col2),
        .tray_w0(tray_w0), .tray_w1(tray_w1), .tray_w2(tray_w2),
        .tray_h0(tray_h0), .tray_h1(tray_h1), .tray_h2(tray_h2),
        .score(score), .grade(grade),
        .move_time(move_val[5:0]), .ice_time(ice_val[5:0]), .rot_time(rot_val[5:0]),
        .qa(qa), .qb(qb), .qop(qop), .qans(eff_qans), .quiz_time(quiz_time),
        .final_grade(gc_final_grade),
        .mouse_x(mouse_x), .mouse_y(mouse_y), .mouse_active(mouse_active), .hid_mode(hid_mode),
        .hid_dbg_st(hid_dbg_st), .hid_dbg_rx(hid_dbg_rx),
        .hid_dbg_cnt(hid_dbg_cnt), .hid_dbg_lines(hid_dbg_lines),
        .dragging(gc_dragging), .drag_slot(gc_drag_slot),
        .pred_clear_mask(pred_clear_mask), .fx_clear_mask(gc_fx_mask),
        .fx_phase(gc_fx_phase), .cut_mode(gc_cut_mode),
        .cut_old_grade(gc_cut_old_grade), .cut_new_grade(gc_cut_new_grade),
        .cut_old_score(gc_cut_old_score), .cut_new_score(gc_cut_new_score),
        .vga_r(VGA_R), .vga_g(VGA_G), .vga_b(VGA_B),
        .hs_out(VGA_HS), .vs_out(VGA_VS)
    );

    seg7_driver #(.DIV(25000)) u_seg(
        .clk(clk), .rst_n(rst_n), .score(score), .grade(grade),
        .move_time(move_val[5:0]), .move_en(move_en_lvl),
        .bomb_count(bomb_count), .bomb_active(bomb_active),
        .an(AN), .seg({seg_ca,seg_cb,seg_cc,seg_cd,seg_ce,seg_cf,seg_cg}), .dp(seg_dp)
    );
    assign CA = seg_ca; assign CB = seg_cb; assign CC = seg_cc; assign CD = seg_cd;
    assign CE = seg_ce; assign CF = seg_cf; assign CG = seg_cg; assign DP = seg_dp;

    // school chime when the grade goes up during a game (not while picking the start grade on START)
    reg [2:0] grade_q;
    reg       sfx_bell;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            grade_q <= 3'd0; sfx_bell <= 1'b0;
        end else begin
            grade_q  <= grade;
            sfx_bell <= (grade > grade_q) && (gc_state != 5'd13);
        end
    end

    // grade A: tick once a second during the 3 s before the board rotates
    reg [5:0] rot_q;
    reg       sfx_tick;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rot_q <= 6'd0; sfx_tick <= 1'b0;
        end else begin
            rot_q    <= rot_val[5:0];
            sfx_tick <= (rot_val[5:0] != rot_q) && (rot_val[5:0] <= 6'd3) && (rot_val[5:0] != 6'd0) &&
                        (grade == 3'd4) && (gc_state == 5'd1);
        end
    end

    audio_sfx u_audio(
        .clk(clk), .rst_n(rst_n), .mute(sw_s1[10]),
        .sfx_move(sfx_move), .sfx_place(sfx_place), .sfx_clear(sfx_clear),
        .sfx_defuse(sfx_defuse), .sfx_explode(sfx_explode),
        .sfx_quiz_ok(sfx_quiz_ok), .sfx_quiz_bad(sfx_quiz_bad),
        .sfx_promote(sfx_promote), .sfx_win(sfx_win), .sfx_gameover(sfx_gameover),
        .sfx_bell(sfx_bell), .sfx_tick(sfx_tick),
        .aud_pwm(AUD_PWM), .aud_sd(AUD_SD)
    );

    assign LED[4:0]  = (5'd2 << grade) - 5'd1;
    assign LED[7:5]  = ~gc_slot_used; // remaining unused tray slots
    assign LED[12:8] = {BTNC, BTNR, BTND, BTNL, BTNU};
    assign LED[13]   = |ice;
    assign LED[14]   = bomb_active;
    assign LED[15]   = (gc_state == 5'd14) ? 1'b1 :
                       (gc_state == 5'd15) ? blink[23] : 1'b0;

    // RGB LED LD16: Red = bomb danger (<=2 moves), Green = USB mouse/keybd active, Blue = PS/2 byte activity pulse
    assign LED16_R = (bomb_active && bomb_count <= 4'd2) ? blink[23] : 1'b0;
    assign LED16_G = mouse_active ? 1'b1 : (kbd_active ? blink[23] : 1'b0);
    assign LED16_B = (hid_rx_flash != 21'd0);
endmodule
