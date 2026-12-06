module tb_renderer;
    reg clk = 0, rst_n = 0, video_on = 1, hs_in = 1, vs_in = 1;
    reg [9:0] x = 0, y = 0;
    reg [4:0] screen = 1;
    reg [5:0] anim_cnt = 0;
    reg [63:0] occupied = 0, ice = 0, ghost_mask = 0;
    reg [191:0] color = 0;
    reg ghost_fits = 1, ice_blocking = 0, bomb_active = 0;
    reg [5:0] bomb_pos = 0;
    reg [3:0] bomb_count = 0;
    reg [1:0] sel_sw = 1;
    reg [2:0] slot_used = 0, cursor_col = 3'd7, cursor_row = 3'd3;
    reg [24:0] tm0 = 25'h0000063, tm1 = 25'h0008421, tm2 = 25'h0001C21;
    reg [2:0] tc0 = 3'd4, tc1 = 3'd6, tc2 = 3'd5;
    reg [2:0] tw0 = 3'd2, tw1 = 3'd1, tw2 = 3'd3;
    reg [2:0] th0 = 3'd2, th1 = 3'd4, th2 = 3'd3;
    reg [13:0] score = 14'd820;
    reg [2:0] grade = 3'd3, final_grade = 3'd3;
    reg [5:0] move_time = 6'd17, ice_time = 6'd32, rot_time = 6'd0;
    reg [3:0] qa = 4'b1011, qb = 4'b0110, qans = 4'b1101;
    reg [1:0] qop = 2'd2;
    reg [6:0] quiz_time = 7'd12;
    reg [9:0] mx = 10'd316, my = 10'd196;
    reg m_act = 1'b0, dragging = 1'b0;
    reg [1:0] dslot = 2'd0, hid_mode = 2'd1;
    reg [63:0] pred_clear_mask = 64'd0, fx_clear_mask = 64'd0;
    reg [4:0] fx_phase = 5'd0;
    reg [1:0] cut_mode = 2'd0;
    reg [2:0] cut_old_grade = 3'd0, cut_new_grade = 3'd1;
    reg [13:0] cut_old_score = 14'd160, cut_new_score = 14'd210;
    wire [3:0] vr, vg, vb;
    wire hs_out, vs_out;
    reg fail = 0;

    renderer dut(
        .clk(clk), .rst_n(rst_n), .x(x), .y(y), .hs_in(hs_in), .vs_in(vs_in), .video_on(video_on),
        .screen(screen), .anim_cnt(anim_cnt),
        .occupied(occupied), .color(color), .ice(ice), .ice2(64'd0),
        .shuf_cnt(2'd1), .ham_cnt(2'd1), .auto_on(1'b0),
        .ghost_mask(ghost_mask), .ghost_fits(ghost_fits), .ice_blocking(ice_blocking),
        .bomb_active(bomb_active), .bomb_pos(bomb_pos), .bomb_count(bomb_count),
        .sel_sw(sel_sw), .slot_used(slot_used), .cursor_col(cursor_col), .cursor_row(cursor_row),
        .tray_mask0(tm0), .tray_mask1(tm1), .tray_mask2(tm2),
        .tray_color0(tc0), .tray_color1(tc1), .tray_color2(tc2),
        .tray_w0(tw0), .tray_w1(tw1), .tray_w2(tw2),
        .tray_h0(th0), .tray_h1(th1), .tray_h2(th2),
        .score(score), .grade(grade), .move_time(move_time), .ice_time(ice_time), .rot_time(rot_time),
        .qa(qa), .qb(qb), .qop(qop), .qans(qans), .quiz_time(quiz_time), .final_grade(final_grade),
        .mouse_x(mx), .mouse_y(my), .mouse_active(m_act), .hid_mode(hid_mode),
        .hid_dbg_st(4'hB), .hid_dbg_rx(8'hFA), .hid_dbg_cnt(4'h3), .hid_dbg_lines(2'b11),
        .dragging(dragging), .drag_slot(dslot),
        .pred_clear_mask(pred_clear_mask), .fx_clear_mask(fx_clear_mask),
        .fx_phase(fx_phase), .cut_mode(cut_mode),
        .cut_old_grade(cut_old_grade), .cut_new_grade(cut_new_grade),
        .cut_old_score(cut_old_score), .cut_new_score(cut_new_score),
        .vga_r(vr), .vga_g(vg), .vga_b(vb), .hs_out(hs_out), .vs_out(vs_out)
    );

    always #5 clk = ~clk;

    integer c, fd;
    reg capturing = 0;
    reg [1:0] warmup = 0;
    reg [9:0] wr_x = 0, wr_y = 0;
    reg [3:0] frame_idx = 0;

    task sample_px;
        input [9:0] px, py;
        begin
            @(negedge clk); x = px; y = py; video_on = 1'b1;
            @(posedge clk); // Stage 1 latches (px, py)
            @(posedge clk); #1; // Stage 2 latches RGB
        end
    endtask

    initial begin
        rst_n = 0; repeat(2) @(negedge clk); rst_n = 1;

        // Setup IMG-1 style board
        occupied = 64'h0;
        for (c = 0; c < 5; c = c + 1) begin occupied[7*8 + c] = 1'b1; color[(7*8 + c)*3 +: 3] = 3'd4; end
        for (c = 0; c < 4; c = c + 1) begin occupied[6*8 + c] = 1'b1; color[(6*8 + c)*3 +: 3] = 3'd1; end
        for (c = 4; c < 8; c = c + 1) begin occupied[6*8 + c] = 1'b1; color[(6*8 + c)*3 +: 3] = 3'd6; end
        occupied[5*8 + 0] = 1'b1; color[(5*8 + 0)*3 +: 3] = 3'd1;
        occupied[5*8 + 1] = 1'b1; color[(5*8 + 1)*3 +: 3] = 3'd1;
        occupied[5*8 + 6] = 1'b1; color[(5*8 + 6)*3 +: 3] = 3'd5;
        occupied[4*8 + 6] = 1'b1; color[(4*8 + 6)*3 +: 3] = 3'd5;
        ice[5*8 + 1] = 1'b1; ice[6*8 + 3] = 1'b1; ice[4*8 + 6] = 1'b1;
        ice_blocking = 1'b1;
        bomb_active = 1'b1; bomb_pos = 6'd28; bomb_count = 4'd5;
        ghost_mask = (64'h1 << (3*8+7)) | (64'h1 << (4*8+7)) | (64'h1 << (5*8+7));
        ghost_fits = 1'b1;

        // Quick functional pixel checks
        screen = 5'd1;
        sample_px(10'd208, 10'd304);                 // orange sticky note (nt_base 4)
        if (vr !== 4'hf || vg !== 4'h9 || vb !== 4'h3) fail = 1;
        sample_px(10'd225, 10'd225);                 // ice frame over a cell
        if (vr !== 4'h5 || vg !== 4'ha || vb !== 4'hd) fail = 1;
        @(negedge clk); video_on = 1'b0;
        @(posedge clk); @(posedge clk); #1;
        if (vr !== 4'd0 || vg !== 4'd0 || vb !== 4'd0) fail = 1;
        video_on = 1'b1;

        // Check floating dragged block & arrow cursor
        m_act = 1'b1; dragging = 1'b1; dslot = 2'd0; mx = 10'd316; my = 10'd196;
        sample_px(10'd318, 10'd200); // interior white fill of cursor arrow
        if (vr !== 4'hf || vg !== 4'hf || vb !== 4'hf) fail = 1;
        sample_px(10'd300, 10'd180); // floating 32x32 sticky note (orange tc0=3'd4)
        if (vr !== 4'hf || vg !== 4'h9 || vb !== 4'h3) fail = 1;

        // Check cheat-sheet icon borders (Ice 474,86; GreenGhost 474,178; RedGhost 474,226)
        sample_px(10'd474, 10'd86);
        if (vr !== 4'h5 || vg !== 4'ha || vb !== 4'hd) fail = 1;
        sample_px(10'd474, 10'd178);
        if (vr !== 4'h3 || vg !== 4'ha || vb !== 4'h4) fail = 1;
        sample_px(10'd474, 10'd226);
        if (vr !== 4'hd || vg !== 4'h2 || vb !== 4'h3) fail = 1;

        // Enable predicted clear glow on row 6 (cells 48..55) + show dissolve + cutscenes in +DUMP
        pred_clear_mask = (64'hFF << (6*8));

        if ($test$plusargs("DUMP")) begin
            for (frame_idx = 0; frame_idx < 8; frame_idx = frame_idx + 1) begin
                case (frame_idx)
                    0: begin cut_mode = 2'd0; screen = 5'd13; fd = $fopen("new_start.ppm", "w"); end
                    1: begin cut_mode = 2'd0; screen = 5'd1;  fd = $fopen("new_play.ppm", "w"); end
                    2: begin cut_mode = 2'd0; screen = 5'd6;  fd = $fopen("new_quiz.ppm", "w"); end
                    3: begin cut_mode = 2'd0; screen = 5'd14; fd = $fopen("new_over.ppm", "w"); end
                    4: begin cut_mode = 2'd0; screen = 5'd15; fd = $fopen("new_win.ppm", "w"); end
                    5: begin
                        dragging = 1'b0; m_act = 1'b0; pred_clear_mask = 64'd0;
                        fx_clear_mask = (64'hFF << (7*8)); fx_phase = 5'd22;
                        screen = 5'd17; fd = $fopen("new_clearfx.ppm", "w");
                    end
                    6: begin
                        fx_clear_mask = 64'd0; fx_phase = 5'd20;
                        cut_mode = 2'd1; cut_old_grade = 3'd0; cut_new_grade = 3'd1;
                        cut_old_score = 14'd160; cut_new_score = 14'd210;
                        screen = 5'd18; fd = $fopen("new_promote.ppm", "w");
                    end
                    7: begin
                        fx_clear_mask = 64'd0; fx_phase = 5'd20;
                        cut_mode = 2'd2; cut_old_grade = 3'd2; cut_new_grade = 3'd1;
                        cut_old_score = 14'd450; cut_new_score = 14'd150;
                        screen = 5'd18; fd = $fopen("new_demote.ppm", "w");
                    end
                endcase
                $fwrite(fd, "P3\n640 480\n15\n");
                @(negedge clk);
                x = 0; y = 0; wr_x = 0; wr_y = 0; warmup = 0; capturing = 1;
                wait(capturing == 0);
                $fclose(fd);
            end
        end

        if (fail) $display("FAIL renderer");
        else      $display("PASS renderer");
        $finish;
    end

    always @(negedge clk) begin
        if (capturing) begin
            if (x == 10'd639) begin
                x <= 10'd0;
                y <= (y == 10'd479) ? 10'd0 : (y + 10'd1);
            end else begin
                x <= x + 10'd1;
            end
            if (warmup < 2'd1) begin
                warmup <= warmup + 2'd1;
            end else begin
                $fwrite(fd, "%0d %0d %0d ", vr, vg, vb);
                if (wr_x == 10'd639) begin
                    $fwrite(fd, "\n");
                    $fflush(fd);
                    wr_x <= 10'd0;
                    if (wr_y == 10'd479) begin
                        wr_y <= 10'd0;
                        capturing <= 1'b0;
                    end else begin
                        wr_y <= wr_y + 10'd1;
                    end
                end else begin
                    wr_x <= wr_x + 10'd1;
                end
            end
        end
    end
endmodule
