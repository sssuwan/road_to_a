module tb_game_full;
    reg CLK = 0;
    reg CPU_RESETN = 1;
    reg BTNU = 0, BTND = 0, BTNL = 0, BTNR = 0, BTNC = 0;
    reg [15:0] SW = 16'd0;
    tri1 PS2_CLK, PS2_DATA;
    reg dev_clk_low = 0, dev_data_low = 0;
    assign PS2_CLK  = dev_clk_low  ? 1'b0 : 1'bz;
    assign PS2_DATA = dev_data_low ? 1'b0 : 1'bz;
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

    // Info cards (state 19) wait for BTNC: the testbench dismisses them right away
    always @(posedge CLK) begin
        if (dut.u_gc.state == 5'd19) force dut.u_gc.pulse_c = 1'b1;
        else release dut.u_gc.pulse_c;
    end
    defparam dut.u_hid.LISTEN_CYCLES = 300;
    defparam dut.u_hid.INHIBIT_CYCLES = 40;
    defparam dut.u_hid.RTS_CYCLES = 12;
    defparam dut.u_hid.REL_SETTLE = 2;
    defparam dut.u_hid.CMD_TIMEOUT = 4000;
    defparam dut.u_hid.ID_WAIT = 700;
    defparam dut.u_hid.BAT_TIMEOUT = 4000;
    defparam dut.u_hid.BIT_TIMEOUT = 800;
    defparam dut.u_hid.RETRY_CYCLES = 600;
    always #5 CLK = ~CLK;

    task ps2_recv_cmd;
        integer k;
        begin
            wait (dut.u_hid.ll_st === 4'd2); // L_TX_INHIBIT
            wait (PS2_CLK === 1'b0);
            wait (PS2_CLK === 1'b1 && PS2_DATA === 1'b0);
            repeat (60) @(posedge CLK);
            for (k = 0; k < 10; k = k + 1) begin
                dev_clk_low = 1; repeat (64) @(posedge CLK);
                dev_clk_low = 0; repeat (64) @(posedge CLK);
            end
            dev_data_low = 1; repeat (20) @(posedge CLK);
            dev_clk_low = 1; repeat (64) @(posedge CLK);
            dev_clk_low = 0; dev_data_low = 0;
            repeat (60) @(posedge CLK);
        end
    endtask

    task ps2_send_byte;
        input [7:0] d;
        reg par;
        integer k;
        begin
            par = ~(^d);
            dev_data_low = 1; repeat (24) @(posedge CLK);
            dev_clk_low = 1; repeat (64) @(posedge CLK);
            dev_clk_low = 0; repeat (64) @(posedge CLK);
            for (k = 0; k < 8; k = k + 1) begin
                dev_data_low = ~d[k]; repeat (12) @(posedge CLK);
                dev_clk_low = 1; repeat (64) @(posedge CLK);
                dev_clk_low = 0; repeat (64) @(posedge CLK);
            end
            dev_data_low = ~par; repeat (12) @(posedge CLK);
            dev_clk_low = 1; repeat (64) @(posedge CLK);
            dev_clk_low = 0; repeat (64) @(posedge CLK);
            dev_data_low = 0; repeat (12) @(posedge CLK);
            dev_clk_low = 1; repeat (64) @(posedge CLK);
            dev_clk_low = 0; repeat (64) @(posedge CLK);
        end
    endtask

    task ps2_move_step;
        input left_btn;
        input signed [8:0] dx;
        input signed [8:0] dy_screen;
        reg signed [8:0] dy_ps2;
        reg [7:0] b0;
        begin
            dy_ps2 = -dy_screen;
            b0 = {1'b0, 1'b0, dy_ps2[8], dx[8], 1'b1, 1'b0, 1'b0, left_btn};
            ps2_send_byte(b0);
            ps2_send_byte(dx[7:0]);
            ps2_send_byte(dy_ps2[7:0]);
            repeat (20) @(posedge CLK);
        end
    endtask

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

    task wait_state; input [4:0] s; input integer err; begin
        guard = 0;
        while (dut.u_gc.state !== s && guard < 1200) begin step; guard = guard + 1; end
        if (guard >= 1200) begin ok = 0; if (fail_id == 0) fail_id = err; end
    end endtask

    task reset_game; input [2:0] g; begin
        SW = 16'd0;
        SW[15 - g] = 1'b1;
        CPU_RESETN = 1'b0; repeat (16) step; CPU_RESETN = 1'b1;
        repeat (16) step;
        wait_state(5'd13, 100);
        press_btn(3'd4);
        wait_state(5'd1, 101);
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
        if (dut.u_gc.cursor_col !== col || dut.u_gc.cursor_row !== row) begin
            ok = 0; if (fail_id == 0) fail_id = 102;
        end
    end endtask

    task place_unused; input [2:0] col, row; begin
        pick_slot(!dut.u_gc.slot_used[0] ? 2'd0 :
                  !dut.u_gc.slot_used[1] ? 2'd1 : 2'd2);
        move_to(col, row);
        press_btn(3'd4);
    end endtask

    integer m, rscan, cscan;
    reg found_cell;
    reg [2:0] bcol, brow, tcol, trow;

    task find_safe_cell; input [2:0] avoid_r, avoid_c; begin
        found_cell = 0;
        tcol = 0; trow = 0;
        for (rscan = 0; rscan < 8; rscan = rscan + 1) begin
            for (cscan = 0; cscan < 8; cscan = cscan + 1) begin
                if (!found_cell && rscan[2:0] != avoid_r && cscan[2:0] != avoid_c &&
                    (rscan[0] == cscan[0]) && !dut.occupied[rscan * 8 + cscan]) begin
                    trow = rscan[2:0];
                    tcol = cscan[2:0];
                    found_cell = 1;
                end
            end
        end
    end endtask

    initial begin
        // 1. REAL line clear scoring (+4 + +4 + +10 = 18 points)
        reset_game(3'd0);
        force dut.u_gc.tray0 = 4'd1; // 1x4 horiz
        force dut.u_gc.tray1 = 4'd1;
        force dut.u_gc.tray2 = 4'd9; // 1x1
        pick_slot(2'd0); move_to(3'd0, 3'd0); press_btn(3'd4); wait_state(5'd1, 1);
        pick_slot(2'd1); move_to(3'd4, 3'd0); press_btn(3'd4); wait_state(5'd1, 2);
        if (dut.occupied[7:0] !== 8'd0 || dut.score !== 14'd18) begin
            ok = 0; if (fail_id == 0) fail_id = 3;
        end
        release dut.u_gc.tray0; release dut.u_gc.tray1; release dut.u_gc.tray2;

        // 2. REAL Bomb Explosion (8 moves -> 0 -> EXPLODE -> QUIZ) + Correct (+30) & Wrong (C->D)
        reset_game(3'd2); // Grade C (score 400)
        force dut.u_gc.tray0 = 4'd9; // 1x1 dot
        force dut.u_gc.tray1 = 4'd9;
        force dut.u_gc.tray2 = 4'd9;
        // 3 moves to spawn bomb
        for (m = 0; m < 3; m = m + 1) begin
            find_safe_cell(3'd7, 3'd7);
            place_unused(tcol, trow);
            wait_state(5'd1, 10 + m);
        end
        if (!dut.bomb_active || dut.bomb_count !== 4'd8) begin ok = 0; if (fail_id == 0) fail_id = 15; end
        bcol = dut.bomb_pos[2:0];
        brow = dut.bomb_pos[5:3];
        // Place 8 moves NOT on bomb's row/col -> must explode naturally!
        for (m = 0; m < 8; m = m + 1) begin
            find_safe_cell(brow, bcol);
            place_unused(tcol, trow);
            if (m < 7) wait_state(5'd1, 20 + m);
            else wait_state(5'd6, 28);
        end
        // Answer right (+30)
        SW[3:0] = dut.u_quiz.result;
        press_btn(3'd4);
        wait_state(5'd1, 29);
        if (dut.score < 14'd430) begin ok = 0; if (fail_id == 0) fail_id = 30; end

        // Next bomb: 3 unused moves to spawn, then 8 moves -> explode -> wrong answer -> C->D (150)
        for (m = 0; m < 3; m = m + 1) begin
            find_safe_cell(3'd7, 3'd7);
            place_unused(tcol, trow);
            wait_state(5'd1, 31 + m);
        end
        if (!dut.bomb_active || dut.bomb_count !== 4'd8) begin ok = 0; if (fail_id == 0) fail_id = 35; end
        bcol = dut.bomb_pos[2:0]; brow = dut.bomb_pos[5:3];
        for (m = 0; m < 8; m = m + 1) begin
            find_safe_cell(brow, bcol);
            place_unused(tcol, trow);
            if (m < 7) wait_state(5'd1, 40 + m);
            else wait_state(5'd6, 48);
        end
        SW[3:0] = dut.u_quiz.result + 4'd1;
        press_btn(3'd4);
        wait_state(5'd1, 49);
        if (dut.grade !== 3'd1 || dut.score !== 14'd150) begin ok = 0; if (fail_id == 0) fail_id = 50; end
        release dut.u_gc.tray0; release dut.u_gc.tray1; release dut.u_gc.tray2;

        // 3. REAL Bomb Defuse (+50)
        reset_game(3'd2);
        force dut.u_gc.tray0 = 4'd9; force dut.u_gc.tray1 = 4'd9; force dut.u_gc.tray2 = 4'd9;
        for (m = 0; m < 3; m = m + 1) begin
            place_unused(m[2:0], 3'd7); wait_state(5'd1, 51);
        end
        force dut.u_bomb.pos = 6'd0;
        for (m = 1; m < 8; m = m + 1) begin
            place_unused(m[2:0], 3'd0); wait_state(5'd1, 52);
        end
        begin : blk_defuse
            reg [13:0] sc_before;
            sc_before = dut.score;
            place_unused(3'd0, 3'd0); wait_state(5'd1, 53);
            if (dut.bomb_active || (dut.score - sc_before) < 14'd60) begin ok = 0; if (fail_id == 0) fail_id = 54; end
        end
        release dut.u_bomb.pos;
        release dut.u_gc.tray0; release dut.u_gc.tray1; release dut.u_gc.tray2;

        // 4. Ice freeze + 40s melt + verify NO infinite S_MELT loop when ice==0
        reset_game(3'd1); // Grade D
        force dut.u_gc.tray0 = 4'd9; force dut.u_gc.tray1 = 4'd9; force dut.u_gc.tray2 = 4'd9;
        repeat (600) step;
        if (dut.u_gc.state !== 5'd1) begin ok = 0; if (fail_id == 0) fail_id = 60; end
        for (m = 0; m < 5; m = m + 1) begin
            pick_slot((m % 3)); move_to(m[2:0], 3'd0); press_btn(3'd4); wait_state(5'd1, 61);
        end
        if ((|dut.ice) !== 1'b1 || LED[13] !== 1'b1) begin ok = 0; if (fail_id == 0) fail_id = 62; end
        guard = 0;
        while ((|dut.ice) && guard < 20000) begin step; guard = guard + 1; end
        if ((|dut.ice) !== 1'b0) begin ok = 0; if (fail_id == 0) fail_id = 63; end
        repeat (500) begin
            step;
            if (dut.u_gc.melt_en) begin ok = 0; if (fail_id == 0) fail_id = 64; end
        end
        wait_state(5'd1, 65);
        release dut.u_gc.tray0; release dut.u_gc.tray1; release dut.u_gc.tray2;

        // 5. Grade A 90-degree CW rotation (stretch goal)
        reset_game(3'd4); // Grade A
        force dut.u_gc.tray0 = 4'd9;
        pick_slot(2'd0); move_to(3'd0, 3'd0); press_btn(3'd4); wait_state(5'd1, 70);
        if (dut.occupied[0] !== 1'b1) begin ok = 0; if (fail_id == 0) fail_id = 71; end
        guard = 0;
        while (dut.occupied[7] !== 1'b1 && guard < 20000) begin step; guard = guard + 1; end
        if (dut.occupied[0] !== 1'b0 || dut.occupied[7] !== 1'b1) begin ok = 0; if (fail_id == 0) fail_id = 72; end
        release dut.u_gc.tray0;

        // 6. WIN at 2000 + GAME OVER final_grade + restart clears board & relatches grade
        reset_game(3'd0);
        force dut.u_score.score = 14'd2000;
        pick_slot(2'd0); press_btn(3'd4); wait_state(5'd15, 80);
        release dut.u_score.score;
        press_btn(3'd4); wait_state(5'd13, 81);

        SW = 16'd0; SW[15] = 1'b1; repeat (8) step; press_btn(3'd4); wait_state(5'd1, 82);
        force dut.u_score.score = 14'd160;
        pick_slot(2'd0); move_to(3'd0, 3'd0); press_btn(3'd4); wait_state(5'd1, 83);
        release dut.u_score.score;
        if (dut.grade !== 3'd1) begin ok = 0; if (fail_id == 0) fail_id = 84; end
        force dut.ghost_fits = 1'b0;
        force dut.u_gc.shuf_cnt = 2'd0;   // no helpers left -> straight to GAME OVER
        force dut.u_gc.ham_cnt = 2'd0;
        force dut.u_gc.state = 5'd10;
        force dut.u_gc.check_cnt = 8'd0;
        step; step;
        release dut.u_gc.state; release dut.u_gc.check_cnt;
        wait_state(5'd14, 85);
        if (dut.u_gc.final_grade !== 3'd1 || LED[15] !== 1'b1) begin ok = 0; if (fail_id == 0) fail_id = 86; end
        release dut.ghost_fits;
        release dut.u_gc.shuf_cnt; release dut.u_gc.ham_cnt;
        press_btn(3'd4); wait_state(5'd13, 87);
        SW = 16'd0; SW[13] = 1'b1; // Grade C (400)
        repeat (16) step;
        press_btn(3'd4); wait_state(5'd1, 88);
        if (dut.occupied !== 64'd0 || dut.grade !== 3'd2 || dut.score !== 14'd400) begin
            ok = 0; if (fail_id == 0) fail_id = 89;
        end

        // 7. End-to-end PS/2 Mouse drag-and-drop from Tray Slot 0 onto Board (2,2) + Demo jump switches
        reset_game(3'd0);
        force dut.u_gc.tray0 = 4'd9; // 1x1 block in Slot 0
        ps2_recv_cmd();              // 0xFF Reset
        ps2_send_byte(8'hFA);
        ps2_send_byte(8'hAA);
        ps2_send_byte(8'h00);        // Mouse ID
        ps2_recv_cmd();              // 0xF4 Enable Data Reporting
        ps2_send_byte(8'hFA);
        repeat (40) @(posedge CLK);
        if (!dut.mouse_active || LED16_G !== 1'b1) begin ok = 0; if (fail_id == 0) fail_id = 89; end
        // Move cursor from center (320, 240) to Slot 0 (208, 390): dx=-112, dy=+150 screen
        ps2_move_step(1'b0, -9'sd112, 9'sd150);
        // Press left button to grab Slot 0
        ps2_move_step(1'b1, 9'sd0, 9'sd0);
        if (!dut.u_gc.dragging || dut.u_gc.drag_slot !== 2'd0) begin ok = 0; if (fail_id == 0) fail_id = 90; end
        // Drag from (208, 390) to Board cell (col=2, row=2) center (272, 144): dx=+64, dy=-246
        ps2_move_step(1'b1, 9'sd64, -9'sd120);
        ps2_move_step(1'b1, 9'sd0,  -9'sd126);
        // Release left button to place on board (2,2) -> cell 2*8+2 = 18
        ps2_move_step(1'b0, 9'sd0, 9'sd0);
        wait_state(5'd1, 91);
        if (dut.occupied[18] !== 1'b1 || dut.score !== 14'd1) begin ok = 0; if (fail_id == 0) fail_id = 92; end
        release dut.u_gc.tray0;

        // Flip SW[11] UP mid-game -> instant demo jump to Grade A (1200) with clean board
        SW[11] = 1'b1;
        repeat (40) step;
        wait_state(5'd1, 93);
        if (dut.grade !== 3'd4 || dut.score !== 14'd1200 || dut.occupied !== 64'd0) begin
            ok = 0; if (fail_id == 0) fail_id = 94;
        end

        // 8. Mouse only: a USB keyboard is detected but ignored (Right + Down + '2' + Space must NOT place anything)
        reset_game(3'd0);
        force dut.u_gc.tray1 = 4'd9; // 1x1 block in Slot 1
        ps2_recv_cmd();              // 0xFF Reset
        ps2_send_byte(8'hFA);
        ps2_send_byte(8'hAA);
        ps2_recv_cmd();              // 0xF2 Read ID
        ps2_send_byte(8'hFA);
        ps2_send_byte(8'hAB);
        ps2_send_byte(8'h83);        // Keyboard ID
        ps2_recv_cmd();              // 0xF4 Enable Scanning
        ps2_send_byte(8'hFA);
        repeat (40) @(posedge CLK);
        if (dut.u_hid.dev_mode !== 2'd2 || dut.mouse_active || LED16_G !== 1'b0) begin ok = 0; if (fail_id == 0) fail_id = 95; end
        ps2_send_byte(8'hE0); ps2_send_byte(8'h74); // Right Arrow
        ps2_send_byte(8'hE0); ps2_send_byte(8'h72); // Down Arrow
        ps2_send_byte(8'h1E);                       // '2'
        ps2_send_byte(8'h29);                       // Space
        ps2_send_byte(8'hF0); ps2_send_byte(8'h29); // Release Space
        repeat (2000) @(posedge CLK);
        if (dut.u_gc.state !== 5'd1) begin ok = 0; if (fail_id == 0) fail_id = 96; end
        if (dut.occupied !== 64'd0 || dut.score !== 14'd0 || dut.u_gc.cursor_row !== 3'd0 || dut.u_gc.cursor_col !== 3'd0) begin
            ok = 0; if (fail_id == 0) fail_id = 97;
        end
        release dut.u_gc.tray1;

        if (ok) $display("PASS game_full");
        else $display("FAIL game_full: err=%0d state=%0d grade=%0d score=%0d", fail_id, dut.u_gc.state, dut.grade, dut.score);
        $finish;
    end

    initial begin
        #20000000;
        $display("FAIL game_full: watchdog timeout fail_id=%0d state=%0d hid_st=%0d ll_st=%0d dev_mode=%0d",
                 fail_id, dut.u_gc.state, dut.u_hid.mgr_st, dut.u_hid.ll_st, dut.u_hid.dev_mode);
        $finish;
    end
endmodule
