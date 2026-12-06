module tb_game_ctrl;
    reg clk = 0, rst_n = 0, tick = 0;
    reg pu = 0, pd = 0, pl = 0, pr = 0, pc = 0;
    reg [1:0] sel_sw = 0;
    reg [3:0] ans_sw = 0;
    reg [2:0] start_grade = 0;
    reg demo_jump = 0;
    reg [9:0] mouse_x = 0, mouse_y = 0;
    reg mouse_btn_left = 0, mouse_left_press = 0, mouse_left_release = 0, mouse_right_press = 0;
    reg kbd_slot_set = 0, kbd_cycle_slot = 0;
    reg [1:0] kbd_slot_val = 0;
    reg [2:0] drag_w = 3'd1, drag_h = 3'd1;
    reg [63:0] ghost_mask = 64'hf;
    reg ghost_fits = 1;
    reg [2:0] sel_shape_color = 3'd4;
    reg [63:0] clear_mask = 0, occupied = 0, ice = 0, freeze_mask = 0;
    reg freeze_valid = 0, bomb_active = 0, bomb_defused = 0, bomb_exploded = 0;
    reg [5:0] bomb_pos = 0;
    reg [3:0] bomb_count = 0;
    reg quiz_correct = 0, quiz_wrong = 0, quiz_timeout = 0, move_zero = 0, ice_zero = 0, rot_zero = 0;
    reg [13:0] score = 0;
    reg [2:0] grade = 0;
    reg [15:0] rand = 16'h1234;
    wire [4:0] state;
    wire [2:0] cursor_col, cursor_row, slot_used, place_color, check_col, check_row, final_grade;
    wire [1:0] sel_idx, check_slot, drag_slot;
    wire dragging, quiz_clear, quiz_click_submit;
    wire place_en, clear_en, melt_en, ice_set_en, explode_en, rotate_en;
    wire score_load_en, score_add_en, score_sub_en;
    wire lvl_chk_en, lvl_demote_en, freeze_trigger, bomb_trigger, bomb_finish, bomb_move_pulse;
    wire quiz_start, lfsr_advance, move_load, move_en, ice_load, ice_en, rot_load, rot_en, start_load;
    wire [63:0] clear_mask_out;
    wire [13:0] score_load_val, score_add_amt, score_sub_amt;
    wire [3:0] tray0, tray1, tray2;
    wire [63:0] fx_mask;
    wire [4:0]  fx_phase;
    wire [1:0]  cut_mode;
    wire [2:0]  cut_old_grade, cut_new_grade;
    wire [13:0] cut_old_score, cut_new_score;
    wire sfx_move, sfx_place, sfx_clear, sfx_defuse, sfx_explode;
    wire sfx_quiz_ok, sfx_quiz_bad, sfx_promote, sfx_win, sfx_gameover;
    reg fail = 0;
    integer guard;

    game_ctrl #(.CLEAR_FX_CYCLES(32), .CUTSCENE_CYCLES(32)) dut(
        .clk(clk), .rst_n(rst_n), .tick(tick),
        .pulse_u(pu), .pulse_d(pd), .pulse_l(pl), .pulse_r(pr), .pulse_c(pc),
        .sel_sw(sel_sw), .ans_sw(ans_sw), .start_grade(start_grade), .demo_jump(demo_jump),
        .mouse_x(mouse_x), .mouse_y(mouse_y), .mouse_btn_left(mouse_btn_left),
        .mouse_left_press(mouse_left_press), .mouse_left_release(mouse_left_release),
        .mouse_right_press(mouse_right_press),
        .kbd_slot_set(kbd_slot_set), .kbd_slot_val(kbd_slot_val), .kbd_cycle_slot(kbd_cycle_slot),
        .drag_w(drag_w), .drag_h(drag_h),
        .ghost_mask(ghost_mask), .ghost_fits(ghost_fits), .sel_shape_color(sel_shape_color),
        .clear_mask(clear_mask), .n_clear(5'd1), .occupied(occupied), .ice(ice),
        .freeze_mask(freeze_mask), .freeze_valid(freeze_valid), .freeze_done(1'b1),
        .bomb_active(bomb_active), .bomb_pos(bomb_pos), .bomb_count(bomb_count),
        .bomb_defused(bomb_defused), .bomb_exploded(bomb_exploded),
        .quiz_correct(quiz_correct), .quiz_wrong(quiz_wrong), .quiz_timeout(quiz_timeout),
        .move_zero(move_zero), .ice_zero(ice_zero), .rot_zero(rot_zero),
        .score(score), .grade(grade), .rand(rand),
        .shuffle_req(1'b0), .hammer_req(1'b0), .auto_on(1'b0), .pred_n(5'd0), .pred_bomb(1'b0),
        .scan_active(), .clear_custom(), .shuf_cnt(), .ham_cnt(),
        .state(state), .cursor_col(cursor_col), .cursor_row(cursor_row), .slot_used(slot_used),
        .sel_idx(sel_idx), .dragging(dragging), .drag_slot(drag_slot),
        .quiz_clear(quiz_clear), .quiz_click_submit(quiz_click_submit),
        .place_en(place_en), .place_color(place_color), .clear_en(clear_en),
        .clear_mask_out(clear_mask_out), .melt_en(melt_en), .ice_set_en(ice_set_en),
        .explode_en(explode_en), .rotate_en(rotate_en),
        .score_load_en(score_load_en), .score_load_val(score_load_val),
        .score_add_en(score_add_en), .score_add_amt(score_add_amt),
        .score_sub_en(score_sub_en), .score_sub_amt(score_sub_amt),
        .lvl_chk_en(lvl_chk_en), .lvl_demote_en(lvl_demote_en),
        .freeze_trigger(freeze_trigger), .bomb_trigger(bomb_trigger),
        .bomb_finish(bomb_finish), .bomb_move_pulse(bomb_move_pulse),
        .quiz_start(quiz_start), .lfsr_advance(lfsr_advance),
        .move_load(move_load), .move_en(move_en), .ice_load(ice_load), .ice_en(ice_en),
        .rot_load(rot_load), .rot_en(rot_en), .start_load(start_load),
        .tray0(tray0), .tray1(tray1), .tray2(tray2), .final_grade(final_grade),
        .check_col(check_col), .check_row(check_row), .check_slot(check_slot),
        .fx_mask(fx_mask), .fx_phase(fx_phase), .cut_mode(cut_mode),
        .cut_old_grade(cut_old_grade), .cut_new_grade(cut_new_grade),
        .cut_old_score(cut_old_score), .cut_new_score(cut_new_score),
        .sfx_move(sfx_move), .sfx_place(sfx_place), .sfx_clear(sfx_clear),
        .sfx_defuse(sfx_defuse), .sfx_explode(sfx_explode),
        .sfx_quiz_ok(sfx_quiz_ok), .sfx_quiz_bad(sfx_quiz_bad),
        .sfx_promote(sfx_promote), .sfx_win(sfx_win), .sfx_gameover(sfx_gameover)
    );

    always #5 clk = ~clk;
    task step; begin @(posedge clk); #1; end endtask
    task wait_state; input [4:0] s; begin
        guard = 0;
        while (state !== s && guard < 600) begin
            // the info card (state 19) waits for BTNC: dismiss it
            if (state === 5'd19 && s !== 5'd19) begin pc = 1'b1; step; pc = 1'b0; end
            else step;
            guard = guard + 1;
        end
        if (guard >= 600) fail = 1;
    end endtask

    initial begin
        rst_n = 0; repeat (2) @(negedge clk); rst_n = 1;
        if (state !== 5'd13) fail = 1;
        step;
        if (!start_load) fail = 1;
        @(negedge clk); pc = 1; step; @(negedge clk); pc = 0;
        if (state !== 5'd0) fail = 1;
        step;
        if (!clear_en || !score_load_en || score_load_val !== 14'd0) fail = 1;
        wait_state(5'd1);

        @(negedge clk); pd = 1; step; @(negedge clk); pd = 0;
        if (cursor_row !== 3'd1) fail = 1;

        ghost_fits = 1; ghost_mask = 64'hf;
        @(negedge clk); pc = 1; step; @(negedge clk); pc = 0;
        if (state !== 5'd2) fail = 1;
        step;
        if (!place_en || !score_add_en || score_add_amt !== 14'd4 || !bomb_move_pulse) fail = 1;
        wait_state(5'd3);
        step;
        if (!score_add_en || score_add_amt !== 14'd10 || state !== 5'd17) fail = 1;
        guard = 0;
        while (!clear_en && guard < 80) begin step; guard = guard + 1; end
        if (!clear_en) fail = 1;
        wait_state(5'd8);
        guard = 0;
        while (!lvl_chk_en && guard < 20) begin step; guard = guard + 1; end
        if (!lvl_chk_en) fail = 1;

        // Grade promotion triggers Goose Cutscene (S_CUTSCENE = 18, cut_mode = 1, +50 bonus)
        wait_state(5'd1);
        @(negedge clk); sel_sw = 2'd2; score = 14'd160; grade = 3'd0; step;
        @(negedge clk); pc = 1; step; @(negedge clk); pc = 0;
        wait_state(5'd18);
        if (cut_mode !== 2'd1 || cut_old_grade !== 3'd0 || cut_new_grade !== 3'd1 || cut_new_score !== 14'd210) fail = 1;
        wait_state(5'd1);
        score = 14'd0; grade = 3'd0;

        // Mouse drag-and-drop: grab Slot 1, drag to (col=2, row=2), release to place
        wait_state(5'd1);
        @(negedge clk);
        mouse_x = 10'd320; mouse_y = 10'd390; mouse_btn_left = 1'b1; mouse_left_press = 1'b1;
        step;
        @(negedge clk); mouse_left_press = 1'b0;
        if (!dragging || drag_slot !== 2'd1 || sel_idx !== 2'd1) fail = 1;
        @(negedge clk);
        mouse_x = 10'd272; mouse_y = 10'd144; // center of cell (col=2, row=2)
        step;
        if (cursor_col !== 3'd2 || cursor_row !== 3'd2) fail = 1;
        @(negedge clk);
        mouse_btn_left = 1'b0; mouse_left_release = 1'b1;
        step;
        @(negedge clk); mouse_left_release = 1'b0;
        wait_state(5'd2);

        // Demo jump from active play straight to grade A (1200)
        wait_state(5'd1);
        @(negedge clk);
        start_grade = 3'd4; demo_jump = 1'b1;
        step;
        @(negedge clk); demo_jump = 1'b0;
        if (state !== 5'd0 || !quiz_clear) fail = 1;
        step;
        if (score_load_val !== 14'd1200) fail = 1;

        if (fail) $display("FAIL game_ctrl"); else $display("PASS game_ctrl");
        $finish;
    end
endmodule
