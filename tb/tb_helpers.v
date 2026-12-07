// End-to-end checks for the helper / demo features on the full top level:
//   SHUFFLE + HAMMER counters, earn rules, Hammer rules, Shuffle deals blocks that fit,
//   "no moves" prompt instead of GAME OVER, grade info cards and SW7 auto play (Ice 2 removed).
module tb_helpers;
    reg CLK = 0;
    reg CPU_RESETN = 1;
    reg BTNU = 0, BTND = 0, BTNL = 0, BTNR = 0, BTNC = 0;
    reg [15:0] SW = 16'd0;
    tri1 PS2_CLK, PS2_DATA;
    wire [3:0] VGA_R, VGA_G, VGA_B;
    wire VGA_HS, VGA_VS;
    wire [7:0] AN;
    wire CA, CB, CC, CD, CE, CF, CG, DP;
    wire [15:0] LED;
    wire LED16_R, LED16_G, LED16_B, AUD_PWM, AUD_SD;
    integer guard;
    reg ok = 1;
    integer fail_id = 0;

    top dut (
        .CLK100MHZ(CLK), .CPU_RESETN(CPU_RESETN),
        .BTNU(BTNU), .BTND(BTND), .BTNL(BTNL), .BTNR(BTNR), .BTNC(BTNC),
        .SW(SW), .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .AN(AN), .CA(CA), .CB(CB), .CC(CC), .CD(CD), .CE(CE), .CF(CF), .CG(CG), .DP(DP),
        .LED(LED), .LED16_R(LED16_R), .LED16_G(LED16_G), .LED16_B(LED16_B),
        .AUD_PWM(AUD_PWM), .AUD_SD(AUD_SD)
    );
    defparam dut.u_in.DEBOUNCE_CYCLES = 4;
    defparam dut.u_tick.TICK_CYCLES = 100;
    defparam dut.u_seg.DIV = 8;
    defparam dut.u_gc.CLEAR_FX_CYCLES = 32;
    defparam dut.u_gc.CUTSCENE_CYCLES = 32;
    defparam dut.u_gc.AUTO_CYCLES = 64;
    always #5 CLK = ~CLK;

    localparam [4:0] ST_PLAY = 5'd1, ST_CHECK = 5'd10, ST_START = 5'd13, ST_GAMEOVER = 5'd14,
                     ST_CUTSCENE = 5'd18, ST_INFO = 5'd19, ST_SHUF = 5'd20, ST_HAMMER = 5'd21,
                     ST_STUCK = 5'd23, ST_AUTO = 5'd24, ST_QUIZ = 5'd6, ST_EXPLODE = 5'd5;

    // ---- independent fit checker (own shape ROM + placement check) ----
    reg  [3:0] fc_idx = 4'd0;
    reg  [2:0] fc_col = 3'd0, fc_row = 3'd0;
    wire [24:0] fc_mask;
    wire fc_fits;
    shape_rom fc_rom(.idx(fc_idx), .mask(fc_mask), .color(), .width(), .height());
    placement_check fc_pc(.shape_mask(fc_mask), .cursor_col(fc_col), .cursor_row(fc_row),
                          .occupied(dut.occupied), .placed_mask(), .fits(fc_fits));
    reg fits_any;
    integer fp;
    task fits_anywhere; input [3:0] idx; begin
        fits_any = 0;
        fc_idx = idx;
        for (fp = 0; fp < 64; fp = fp + 1) begin
            fc_row = fp[5:3]; fc_col = fp[2:0];
            #1;
            if (fc_fits) fits_any = 1;
        end
    end endtask

    function [3:0] tray_of; input [1:0] s; begin
        tray_of = (s == 2'd0) ? dut.u_gc.tray0 : (s == 2'd1) ? dut.u_gc.tray1 : dut.u_gc.tray2;
    end endfunction

    task fail; input integer id; begin
        ok = 0;
        if (fail_id == 0) begin
            fail_id = id;
            $display("  first failure id=%0d at t=%0t state=%0d shuf=%0d ham=%0d", id, $time,
                     dut.u_gc.state, dut.u_gc.shuf_cnt, dut.u_gc.ham_cnt);
        end
    end endtask

    task step; begin @(posedge CLK); #1; end endtask

    // slot select: flip SW1 / SW2 / SW3 = slot 0 / 1 / 2 (switch change, either way)
    task pick_slot; input [1:0] k; begin
        SW[k + 1] = ~SW[k + 1]; repeat (24) step;
    end endtask
    task press_btn; input [2:0] b; begin
        case (b)
            3'd0: BTNU = 1'b1; 3'd1: BTNL = 1'b1; 3'd2: BTND = 1'b1;
            3'd3: BTNR = 1'b1; 3'd4: BTNC = 1'b1;
        endcase
        repeat (40) @(posedge CLK);
        BTNU = 0; BTNL = 0; BTND = 0; BTNR = 0; BTNC = 0;
        repeat (16) @(posedge CLK);
    end endtask

    task wait_state_n; input [4:0] s; input integer lim; input integer err; begin
        guard = 0;
        while (dut.u_gc.state !== s && guard < lim) begin step; guard = guard + 1; end
        if (guard >= lim) fail(err);
    end endtask
    task wait_state; input [4:0] s; input integer err; begin wait_state_n(s, 4000, err); end endtask

    // stays in state s for n cycles
    task hold_state; input [4:0] s; input integer n; input integer err; begin
        guard = 0;
        while (guard < n) begin
            if (dut.u_gc.state !== s) begin fail(err); guard = n; end
            step; guard = guard + 1;
        end
    end endtask

    // flip a helper switch up (edge = request), then back down
    task flip_sw; input integer b; begin
        SW[b] = 1'b1; repeat (24) step;
        SW[b] = 1'b0; repeat (24) step;
    end endtask

    integer info_seen;
    task reset_game; input [2:0] g; begin
        SW = 16'd0;
        SW[15 - g] = 1'b1;
        CPU_RESETN = 1'b0; repeat (16) step; CPU_RESETN = 1'b1;
        repeat (16) step;
        wait_state(ST_START, 100);
        press_btn(3'd4);
        if (g != 3'd0) begin
            wait_state(ST_INFO, 101);          // above F: the grade card comes first
            hold_state(ST_INFO, 300, 102);     // ...and waits for the player
            press_btn(3'd4);
        end
        wait_state(ST_PLAY, 103);
        if (dut.u_gc.shuf_cnt !== 2'd2 || dut.u_gc.ham_cnt !== 2'd2) fail(104);   // a game starts with 2 + 2
        // the checks below were written for 1 + 1 at the start: set that, then let the game run on
        force dut.u_gc.shuf_cnt = 2'd1; force dut.u_gc.ham_cnt = 2'd1; step;
        release dut.u_gc.shuf_cnt; release dut.u_gc.ham_cnt;
    end endtask

    task move_to; input [2:0] col, row; integer mg; begin
        mg = 0;
        while (dut.u_gc.cursor_col < col && mg < 16) begin press_btn(3'd3); mg = mg + 1; end
        mg = 0;
        while (dut.u_gc.cursor_col > col && mg < 16) begin press_btn(3'd1); mg = mg + 1; end
        mg = 0;
        while (dut.u_gc.cursor_row < row && mg < 16) begin press_btn(3'd2); mg = mg + 1; end
        mg = 0;
        while (dut.u_gc.cursor_row > row && mg < 16) begin press_btn(3'd0); mg = mg + 1; end
        if (dut.u_gc.cursor_col !== col || dut.u_gc.cursor_row !== row) fail(104);
    end endtask

    // place a given shape from the first unused slot at (col,row) and wait for PLAY again
    reg [1:0] ps;
    task place_shape; input [3:0] shp; input [2:0] col, row; input integer err; begin
        ps = !dut.u_gc.slot_used[0] ? 2'd0 : !dut.u_gc.slot_used[1] ? 2'd1 : 2'd2;
        case (ps)
            2'd0: force dut.u_gc.tray0 = shp;
            2'd1: force dut.u_gc.tray1 = shp;
            default: force dut.u_gc.tray2 = shp;
        endcase
        pick_slot(ps);
        repeat (4) step;
        move_to(col, row);
        press_btn(3'd4);
        if (dut.u_gc.slot_used[ps] !== 1'b1) fail(err);
        release dut.u_gc.tray0; release dut.u_gc.tray1; release dut.u_gc.tray2;
        wait_state_n(ST_PLAY, 6000, err + 1);
    end endtask

    // a board pattern that is set directly (board regs keep it after release)
    task set_board; input [63:0] occ; begin
        force dut.u_board.occupied = occ; step;
        release dut.u_board.occupied; step;
    end endtask

    // jump into "no block fits" (S_CHECK with every placement failing)
    task force_no_fit; begin
        force dut.ghost_fits = 1'b0;
        force dut.u_gc.state = ST_CHECK;
        force dut.u_gc.check_cnt = 8'd0;
        step; step;
        release dut.u_gc.state; release dut.u_gc.check_cnt;
    end endtask

    integer k, places, dwell, max_dwell, pops2, pops1;
    reg [4:0] last_st;
    reg [3:0] t_before [0:2];
    reg [2:0] used_before;
    reg [13:0] sc_before;
    reg seen_info, seen_quiz_ok, seen_auto;
    localparam [63:0] CHECKER = 64'hAA55AA55AA55AA55;

    initial begin
        // ---------------------------------------------------------------- 1. start counts
        reset_game(3'd0);
        if (dut.u_gc.shuf_cnt !== 2'd1 || dut.u_gc.ham_cnt !== 2'd1) fail(1);

        // ---------------------------------------------------------------- 2. HAMMER rules
        place_shape(4'd9, 3'd0, 3'd0, 10);                    // block at (0,0)
        if (dut.occupied[0] !== 1'b1) fail(12);
        flip_sw(8);                                            // SW8 -> hammer mode
        wait_state(ST_HAMMER, 13);
        move_to(3'd1, 3'd0); press_btn(3'd4);                  // empty cell: refused
        hold_state(ST_HAMMER, 100, 14);
        if (dut.u_gc.ham_cnt !== 2'd1) fail(15);
        move_to(3'd0, 3'd0); press_btn(3'd4);                  // the block: smashed
        wait_state(ST_PLAY, 16);
        if (dut.occupied[0] !== 1'b0 || dut.u_gc.ham_cnt !== 2'd0) fail(17);
        flip_sw(8);                                            // none left: ignored
        hold_state(ST_PLAY, 200, 18);
        if (dut.u_gc.ham_cnt !== 2'd0) fail(19);
        // the bomb can't be hammered, and a second SW8 flip cancels hammer mode
        force dut.u_gc.ham_cnt = 2'd1; step; release dut.u_gc.ham_cnt;
        place_shape(4'd9, 3'd2, 3'd2, 20);                    // block at cell 18
        force dut.u_gc.bomb_active = 1'b1;
        force dut.u_gc.bomb_pos = 6'd18;
        flip_sw(8); wait_state(ST_HAMMER, 22);
        move_to(3'd2, 3'd2); press_btn(3'd4);
        hold_state(ST_HAMMER, 100, 23);
        if (dut.occupied[18] !== 1'b1) fail(24);
        flip_sw(8); wait_state(ST_PLAY, 25);                   // cancel
        if (dut.u_gc.ham_cnt !== 2'd1 || dut.occupied[18] !== 1'b1) fail(26);
        release dut.u_gc.bomb_active; release dut.u_gc.bomb_pos;

        // ---------------------------------------------------------------- 3. earn SHUFFLE
        // one line -> nothing
        place_shape(4'd1, 3'd0, 3'd3, 30);
        place_shape(4'd1, 3'd4, 3'd3, 32);
        if (dut.occupied[31:24] !== 8'd0) fail(34);
        if (dut.u_gc.shuf_cnt !== 2'd1) fail(35);
        // row 0 + column 7 in one move -> +1
        place_shape(4'd1, 3'd0, 3'd0, 36);
        place_shape(4'd7, 3'd4, 3'd0, 38);
        place_shape(4'd2, 3'd7, 3'd1, 40);
        place_shape(4'd8, 3'd7, 3'd5, 42);
        place_shape(4'd9, 3'd7, 3'd0, 44);
        if (dut.occupied[7:0] !== 8'd0 || dut.occupied[63] !== 1'b0) fail(46);
        if (dut.u_gc.shuf_cnt !== 2'd2) fail(47);
        // the counter stops at 3
        force dut.u_gc.shuf_cnt = 2'd3; step; release dut.u_gc.shuf_cnt;
        place_shape(4'd1, 3'd0, 3'd0, 50);
        place_shape(4'd7, 3'd4, 3'd0, 52);
        place_shape(4'd2, 3'd7, 3'd1, 54);
        place_shape(4'd8, 3'd7, 3'd5, 56);
        place_shape(4'd9, 3'd7, 3'd0, 58);
        if (dut.u_gc.shuf_cnt !== 2'd3) fail(59);

        // ---------------------------------------------------------------- 4. SHUFFLE deals blocks that fit
        // checkerboard: only the 1x1 dot fits anywhere
        set_board(CHECKER);
        used_before = dut.u_gc.slot_used;
        for (k = 0; k < 3; k = k + 1) t_before[k] = tray_of(k);
        flip_sw(9);
        wait_state_n(ST_PLAY, 20000, 60);
        if (dut.u_gc.shuf_cnt !== 2'd2) fail(61);
        for (k = 0; k < 3; k = k + 1) begin
            if (used_before[k]) begin
                if (tray_of(k) !== t_before[k]) fail(62);      // used slots are left alone
            end else begin
                if (tray_of(k) !== 4'd9) fail(63);
                fits_anywhere(tray_of(k)); if (!fits_any) fail(64);
            end
        end
        // empty board: every re-dealt slot gets a different shape than before
        set_board(64'd0);
        force dut.u_gc.slot_used = 3'b000; step; release dut.u_gc.slot_used;
        force dut.u_gc.shuf_cnt = 2'd3; step; release dut.u_gc.shuf_cnt;
        for (k = 0; k < 3; k = k + 1) t_before[k] = tray_of(k);
        flip_sw(9);
        wait_state_n(ST_PLAY, 20000, 68);
        for (k = 0; k < 3; k = k + 1) if (tray_of(k) === t_before[k]) fail(69);
        // nearly full board with one 2x2 hole at rows 5-6, cols 5-6
        set_board(~(64'd3 << 45 | 64'd3 << 53));
        force dut.u_gc.slot_used = 3'b000; step; release dut.u_gc.slot_used;
        flip_sw(9);
        wait_state_n(ST_PLAY, 20000, 65);
        if (dut.u_gc.shuf_cnt !== 2'd1) fail(66);   // 3 -> 2 (empty board) -> 1
        for (k = 0; k < 3; k = k + 1) begin
            fits_anywhere(tray_of(k)); if (!fits_any) fail(67);
        end

        // ---------------------------------------------------------------- 5. stuck -> helpers -> game over
        reset_game(3'd0);
        place_shape(4'd9, 3'd0, 3'd0, 70);
        force_no_fit;
        wait_state(ST_STUCK, 72);
        hold_state(ST_STUCK, 300, 73);                         // waits instead of GAME OVER
        flip_sw(8); wait_state(ST_HAMMER, 74);                 // hammer from the prompt
        move_to(3'd0, 3'd0); press_btn(3'd4);
        wait_state(ST_STUCK, 75);                              // still nothing fits, shuffle left
        if (dut.occupied[0] !== 1'b0 || dut.u_gc.ham_cnt !== 2'd0) fail(76);
        flip_sw(9);                                            // shuffle from the prompt
        wait_state_n(ST_GAMEOVER, 20000, 77);                  // no helpers left -> GAME OVER
        if (dut.u_gc.shuf_cnt !== 2'd0) fail(78);
        release dut.ghost_fits;
        // BTNC does not give up while a helper is left: the player has to use one
        reset_game(3'd0);
        force_no_fit;
        wait_state(ST_STUCK, 79);
        press_btn(3'd4);
        hold_state(ST_STUCK, 300, 80);
        release dut.ghost_fits;

        // ---------------------------------------------------------------- 6. info card after promotion
        reset_game(3'd0);
        force dut.u_score.score = 14'd160;
        pick_slot(2'd0); move_to(3'd0, 3'd0); press_btn(3'd4);
        release dut.u_score.score;
        wait_state_n(ST_CUTSCENE, 4000, 81);
        wait_state_n(ST_INFO, 20000, 82);
        if (dut.grade !== 3'd1) fail(83);
        hold_state(ST_INFO, 500, 84);
        press_btn(3'd4);
        wait_state(ST_PLAY, 85);

        // ---------------------------------------------------------------- 7. earn HAMMER by defusing a bomb (grade C)
        reset_game(3'd2);                                      // also checks the start card
        if (dut.u_gc.ham_cnt !== 2'd1) fail(90);
        force dut.u_gc.tray0 = 4'd9; force dut.u_gc.tray1 = 4'd9; force dut.u_gc.tray2 = 4'd9;
        for (k = 0; k < 3; k = k + 1) begin
            pick_slot(!dut.u_gc.slot_used[0] ? 2'd0 : !dut.u_gc.slot_used[1] ? 2'd1 : 2'd2);
            move_to(k[2:0], 3'd7); press_btn(3'd4); wait_state(ST_PLAY, 91);
        end
        force dut.u_bomb.pos = 6'd0;
        for (k = 1; k < 8; k = k + 1) begin
            pick_slot(!dut.u_gc.slot_used[0] ? 2'd0 : !dut.u_gc.slot_used[1] ? 2'd1 : 2'd2);
            move_to(k[2:0], 3'd0); press_btn(3'd4); wait_state(ST_PLAY, 92);
        end
        if (!dut.bomb_active) fail(93);
        pick_slot(!dut.u_gc.slot_used[0] ? 2'd0 : !dut.u_gc.slot_used[1] ? 2'd1 : 2'd2);
        move_to(3'd0, 3'd0); press_btn(3'd4); wait_state(ST_PLAY, 94);
        if (dut.bomb_active || dut.u_gc.ham_cnt !== 2'd2) fail(95);
        release dut.u_bomb.pos;
        release dut.u_gc.tray0; release dut.u_gc.tray1; release dut.u_gc.tray2;

        // ---------------------------------------------------------------- 8. grade B ice: 3 normal cells, no Ice 2
        reset_game(3'd3);
        force dut.u_gc.tray0 = 4'd9; force dut.u_gc.tray1 = 4'd9; force dut.u_gc.tray2 = 4'd9;
        for (k = 0; k < 5; k = k + 1) begin
            pick_slot(!dut.u_gc.slot_used[0] ? 2'd0 : !dut.u_gc.slot_used[1] ? 2'd1 : 2'd2);
            move_to(k[2:0], 3'd2); press_btn(3'd4); wait_state(ST_PLAY, 100 + k);
        end
        release dut.u_gc.tray0; release dut.u_gc.tray1; release dut.u_gc.tray2;
        pops1 = 0; pops2 = 0;
        for (k = 0; k < 64; k = k + 1) begin
            pops1 = pops1 + dut.ice[k];
            pops2 = pops2 + dut.ice2[k];
        end
        if (pops1 !== 3 || pops2 !== 0) fail(106);
        if ((dut.ice & ~dut.occupied) !== 64'd0) fail(107);
        // all of it melts after its timer
        guard = 0;
        while ((|dut.ice) && guard < 20000) begin step; guard = guard + 1; end
        if ((|dut.ice) !== 1'b0 || (|dut.ice2) !== 1'b0) fail(108);

        // ---------------------------------------------------------------- 9. SW7 auto play
        SW = 16'd0; SW[15] = 1'b1; SW[7] = 1'b1;               // grade F, auto on
        CPU_RESETN = 1'b0; repeat (16) step; CPU_RESETN = 1'b1;
        wait_state_n(ST_PLAY, 3000, 110);                      // START is left by itself
        places = 0; max_dwell = 0; dwell = 0; last_st = dut.u_gc.state;
        seen_info = 0; seen_auto = 0;
        guard = 0;
        while (guard < 300000 && !(seen_info && dut.u_gc.state == ST_PLAY && places >= 40)) begin
            step; guard = guard + 1;
            if (dut.u_gc.place_en) places = places + 1;
            if (dut.u_gc.state == ST_INFO) seen_info = 1;
            if (dut.u_gc.state == ST_AUTO) seen_auto = 1;
            if (dut.u_gc.state == last_st) dwell = dwell + 1;
            else begin dwell = 0; last_st = dut.u_gc.state; end
            if (dwell > max_dwell) max_dwell = dwell;
        end
        $display("  auto play: %0d blocks placed in %0d cycles, grade=%0d score=%0d, longest wait=%0d cycles",
                 places, guard, dut.grade, dut.score, max_dwell);
        if (places < 40) fail(111);
        if (!seen_auto) fail(112);
        if (!seen_info) fail(113);                             // promoted and the card was skipped by itself
        if (max_dwell > 2000) fail(114);
        // the quiz answers itself correctly in auto play
        wait_state(ST_PLAY, 115);
        sc_before = dut.score;
        force dut.u_gc.state = ST_EXPLODE; step; release dut.u_gc.state;
        wait_state(ST_QUIZ, 116);
        if (dut.eff_qans !== dut.u_quiz.result) fail(117);
        guard = 0; seen_quiz_ok = 0;
        while (dut.u_gc.state == ST_QUIZ && guard < 5000) begin
            if (dut.u_gc.quiz_correct) seen_quiz_ok = 1;
            step; guard = guard + 1;
        end
        if (!seen_quiz_ok) fail(118);
        if (dut.grade < 3'd1) fail(119);

        if (ok) $display("PASS helpers");
        else $display("FAIL helpers: err=%0d state=%0d grade=%0d score=%0d", fail_id, dut.u_gc.state, dut.grade, dut.score);
        $finish;
    end

    initial begin
        #200000000;
        $display("FAIL helpers: watchdog timeout fail_id=%0d state=%0d", fail_id, dut.u_gc.state);
        $finish;
    end
endmodule
