module renderer (
    input  wire clk,
    input  wire rst_n,
    input  wire [9:0] x,
    input  wire [9:0] y,
    input  wire hs_in,
    input  wire vs_in,
    input  wire video_on,
    input  wire [4:0] screen,
    input  wire [5:0] anim_cnt,
    input  wire [63:0] occupied,
    input  wire [191:0] color,
    input  wire [63:0] ice,
    input  wire [63:0] ice2,
    input  wire [1:0] shuf_cnt,
    input  wire [1:0] ham_cnt,
    input  wire auto_on,
    input  wire [63:0] ghost_mask,
    input  wire ghost_fits,
    input  wire ice_blocking,
    input  wire bomb_active,
    input  wire [5:0] bomb_pos,
    input  wire [3:0] bomb_count,
    input  wire [1:0] sel_sw,
    input  wire [2:0] slot_used,
    input  wire [2:0] cursor_col,
    input  wire [2:0] cursor_row,
    input  wire [24:0] tray_mask0,
    input  wire [24:0] tray_mask1,
    input  wire [24:0] tray_mask2,
    input  wire [2:0] tray_color0,
    input  wire [2:0] tray_color1,
    input  wire [2:0] tray_color2,
    input  wire [2:0] tray_w0,
    input  wire [2:0] tray_w1,
    input  wire [2:0] tray_w2,
    input  wire [2:0] tray_h0,
    input  wire [2:0] tray_h1,
    input  wire [2:0] tray_h2,
    input  wire [13:0] score,
    input  wire [2:0] grade,
    input  wire [5:0] move_time,
    input  wire [5:0] ice_time,
    input  wire [5:0] rot_time,
    input  wire [3:0] qa,
    input  wire [3:0] qb,
    input  wire [1:0] qop,
    input  wire [3:0] qans,
    input  wire [6:0] quiz_time,
    input  wire [2:0] final_grade,
    input  wire [9:0] mouse_x,
    input  wire [9:0] mouse_y,
    input  wire mouse_active,
    input  wire [1:0] hid_mode,
    input  wire [3:0] hid_dbg_st,
    input  wire [7:0] hid_dbg_rx,
    input  wire [3:0] hid_dbg_cnt,
    input  wire [1:0] hid_dbg_lines,
    input  wire dragging,
    input  wire [1:0] drag_slot,
    input  wire [63:0] pred_clear_mask,
    input  wire [63:0] fx_clear_mask,
    input  wire [4:0]  fx_phase,
    input  wire [1:0]  cut_mode,
    input  wire [2:0]  cut_old_grade,
    input  wire [2:0]  cut_new_grade,
    input  wire [13:0] cut_old_score,
    input  wire [13:0] cut_new_score,
    output reg  [3:0] vga_r,
    output reg  [3:0] vga_g,
    output reg  [3:0] vga_b,
    output reg  hs_out,
    output reg  vs_out
);
    // Screen group mapping: 0=PLAY, 1=START, 2=QUIZ, 3=OVER, 4=WIN
    wire [2:0] scr_grp_w = (screen == 5'd13) ? 3'd1 :
                           (screen == 5'd6)  ? 3'd2 :
                           (screen == 5'd14) ? 3'd3 :
                           (screen == 5'd15) ? 3'd4 : 3'd0;

    // -----------------------------------------------------------------------
    // BRAM ROMs (Stage 0 -> Stage 1 synchronous read)
    // -----------------------------------------------------------------------
    (* rom_style = "block" *) reg [7:0] ui_text_rom [0:16383];
    (* rom_style = "block" *) reg [4:0] sprite_rom  [0:16383];
    initial begin
        $readmemh("ui_text_rom.mem", ui_text_rom);
        $readmemh("sprite_rom.mem", sprite_rom);
    end

    // Stage 0 address computation
    wire [6:0] cc0 = x[9:3];
    wire [4:0] cr0 = y[8:4];
    wire [13:0] scr_base0 = (scr_grp_w == 3'd0) ? 14'd0 :
                            (scr_grp_w == 3'd1) ? 14'd2400 :
                            (scr_grp_w == 3'd2) ? 14'd4800 :
                            (scr_grp_w == 3'd3) ? 14'd7200 : 14'd9600;
    wire [13:0] play_addr0 = scr_base0 + ({9'd0, cr0} << 6) + ({9'd0, cr0} << 4) + {7'd0, cc0};

    // Info card (state 19): "new at this grade" text, ROM 12288 + (grade-1)*1024 + row*64 + col
    // Stuck box (state 23): "no moves" text, ROM 12000 + row*64 + col   (both written by gen_assets.py)
    wire is_info0     = (screen == 5'd19) && (grade != 3'd0);
    wire is_stuck0    = (screen == 5'd23);
    wire in_info_card0 = is_info0 && (x >= 10'd90 && x <= 10'd549 && y >= 10'd58 && y <= 10'd421);
    wire in_info_txt0  = is_info0 && (cr0 >= 5'd7 && cr0 <= 5'd22 && cc0 >= 7'd14 && cc0 <= 7'd65);
    wire in_stuck_box0 = is_stuck0 && (x >= 10'd180 && x <= 10'd459 && y >= 10'd128 && y <= 10'd239);
    wire in_stuck_txt0 = is_stuck0 && (cr0 >= 5'd9 && cr0 <= 5'd13 && cc0 >= 7'd24 && cc0 <= 7'd55);
    wire [4:0]  info_r0 = cr0 - 5'd7;
    wire [6:0]  info_c0 = cc0 - 7'd14;
    wire [2:0]  info_g0 = grade - 3'd1;
    wire [4:0]  stuck_r0 = cr0 - 5'd9;
    wire [6:0]  stuck_c0 = cc0 - 7'd24;
    wire [13:0] text_addr0 = in_info_txt0  ? (14'd12288 + {2'd0, info_g0[1:0], 10'd0} + {5'd0, info_r0[3:0], 6'd0} + {8'd0, info_c0[5:0]}) :
                             in_info_card0 ? 14'd12351 :                       // a space (col 63 is never used)
                             in_stuck_txt0 ? (14'd12000 + {5'd0, stuck_r0[2:0], 6'd0} + {8'd0, stuck_c0[5:0]}) :
                             play_addr0;
    wire no_spr0 = in_info_card0 || in_stuck_box0;

    // Sprite address mux (Stage 0)
    wire is_cut0 = (screen == 5'd18) && (cut_mode != 2'd0);
    wire in_cut_card0 = is_cut0 && (x >= 10'd128 && x <= 10'd511 && y >= 10'd74 && y <= 10'd395);

    wire in_board0 = (x >= 10'd192 && x < 10'd448 && y >= 10'd64 && y < 10'd320);
    wire [2:0] bcol0 = x[9:5] - 3'd6;
    wire [2:0] brow0 = y[9:5] - 3'd2;
    wire [5:0] cell_id0 = {brow0, bcol0};
    wire [4:0] cx0 = x[4:0];
    wire [4:0] cy0 = y[4:0];
    wire in_bbomb0 = (scr_grp_w == 3'd0) && !in_cut_card0 && !no_spr0 && in_board0 && bomb_active && (cell_id0 == bomb_pos) &&
                     (cx0 >= 5'd4 && cx0 < 5'd28 && cy0 >= 5'd4 && cy0 < 5'd28);

    wire in_trophy_top0 = (scr_grp_w == 3'd0) && (x >= 10'd16 && x < 10'd40 && y >= 10'd14 && y < 10'd38);
    wire in_prof_top0   = (scr_grp_w == 3'd0) && (x >= 10'd546 && x < 10'd570 && y >= 10'd14 && y < 10'd38);
    wire in_leg_bomb0   = (scr_grp_w == 3'd0) && !in_cut_card0 && !no_spr0 && (x >= 10'd472 && x < 10'd496 && y >= 10'd128 && y < 10'd152);
    wire in_blast_quiz0 = (scr_grp_w == 3'd2) && (y >= 10'd94 && y < 10'd118) &&
                          ((x >= 10'd120 && x < 10'd144) || (x >= 10'd496 && x < 10'd520));
    wire in_prof_win0   = (scr_grp_w == 3'd4) && (x >= 10'd132 && x < 10'd196 && y >= 10'd196 && y < 10'd260);
    wire in_trophy_win0 = (scr_grp_w == 3'd4) && (x >= 10'd452 && x < 10'd500 && y >= 10'd204 && y < 10'd252);

    // Idle corner mascots on PLAY (bottom-left Goose 64x64, bottom-right PPeem 64x64)
    wire [9:0] y_cg0 = 10'd380 + (anim_cnt[5] ? 10'd2 : 10'd0);
    wire [9:0] y_cp0 = 10'd380 + (anim_cnt[5] ? 10'd0 : 10'd2);
    wire in_corner_goose0 = (scr_grp_w == 3'd0) && !(is_cut0 && cut_mode == 2'd1) && !no_spr0 &&
                            (x >= 10'd40 && x < 10'd104 && y >= y_cg0 && y < y_cg0 + 10'd64);
    wire in_corner_ppeem0 = (scr_grp_w == 3'd0) && !(is_cut0 && cut_mode == 2'd2) && !no_spr0 &&
                            (x >= 10'd532 && x < 10'd596 && y >= y_cp0 && y < y_cp0 + 10'd64);

    // Center Cutscene hero & weapon sprites
    wire [2:0] cut_slide0 = (fx_phase < 5'd8) ? fx_phase[2:0] : 3'd7;
    wire [2:0] cut_inv0   = 3'd7 - cut_slide0;
    wire [9:0] cgoose_x0  = 10'd256 - ({7'd0, cut_inv0} * 10'd28);
    wire [9:0] cgoose_y0  = 10'd126 + (fx_phase[1] ? 10'd0 : 10'd3);
    wire in_cut_goose0    = is_cut0 && (cut_mode == 2'd1) &&
                            (x >= cgoose_x0 && x < cgoose_x0 + 10'd128 && y >= cgoose_y0 && y < cgoose_y0 + 10'd128);

    wire [9:0] cppeem_x0  = 10'd276 + ({7'd0, cut_inv0} * 10'd32);
    wire [9:0] cppeem_y0  = 10'd128;
    wire in_cut_ppeem0    = is_cut0 && (cut_mode == 2'd2) &&
                            (x >= cppeem_x0 && x < cppeem_x0 + 10'd128 && y >= cppeem_y0 && y < cppeem_y0 + 10'd128);

    wire club_swing0      = (fx_phase >= 5'd12 && fx_phase < 5'd16);
    wire club_smash0      = (fx_phase >= 5'd16);
    wire [9:0] cclub_x0   = club_smash0 ? 10'd192 :
                            club_swing0 ? 10'd206 : (cppeem_x0 - 10'd46);
    wire [9:0] cclub_y0   = club_smash0 ? (10'd214 + (fx_phase[0] ? 10'd0 : 10'd2)) :
                            club_swing0 ? 10'd172 : 10'd126;
    wire in_cut_club0     = is_cut0 && (cut_mode == 2'd2) &&
                            (x >= cclub_x0 && x < cclub_x0 + 10'd64 && y >= cclub_y0 && y < cclub_y0 + 10'd64);

    reg [13:0] spr_addr0;
    reg spr_active0;
    wire [9:0] sx_tt = x - 10'd16,  sy_tt = y - 10'd14;
    wire [9:0] sx_pt = x - 10'd546, sy_pt = y - 10'd14;
    wire [9:0] sx_lb = x - 10'd472, sy_lb = y - 10'd128;
    wire [9:0] sx_bq = (x < 10'd320) ? (x - 10'd120) : (x - 10'd496), sy_bq = y - 10'd94;
    wire [9:0] sx_pw = (x - 10'd132) >> 1, sy_pw = (y - 10'd196) >> 1;
    wire [9:0] sx_tw = (x - 10'd452) >> 1, sy_tw = (y - 10'd204) >> 1;
    wire [4:0] bx_bb = cx0 - 5'd4, by_bb = cy0 - 5'd4;
    wire [9:0] sx_cg = x - 10'd40,  sy_cg = y - y_cg0;
    wire [9:0] sx_cp = x - 10'd532, sy_cp = y - y_cp0;
    wire [9:0] sx_mg = x - cgoose_x0, sy_mg = y - cgoose_y0;
    wire [9:0] sx_mp = x - cppeem_x0, sy_mp = y - cppeem_y0;
    wire [9:0] sx_mc = x - cclub_x0,  sy_mc = y - cclub_y0;
    wire [4:0] cl_sx = sx_mc[5:1];
    wire [4:0] cl_sy = club_smash0 ? (5'd31 - sy_mc[5:1]) : sy_mc[5:1];

    always @(*) begin
        spr_addr0 = 14'd0;
        spr_active0 = 1'b0;
        if (in_cut_club0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h1400 + {4'd0, cl_sy, cl_sx};
        end else if (in_cut_goose0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h1000 + {4'd0, sy_mg[6:2], sx_mg[6:2]};
        end else if (in_cut_ppeem0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h2000 + {2'd0, sy_mp[6:1], sx_mp[6:1]};
        end else if (in_corner_goose0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h1000 + {4'd0, sy_cg[5:1], sx_cg[5:1]};
        end else if (in_corner_ppeem0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h2000 + {2'd0, sy_cp[5:0], sx_cp[5:0]};
        end else if (in_bbomb0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0640 + ({9'd0, by_bb} << 4) + ({9'd0, by_bb} << 3) + {9'd0, bx_bb};
        end else if (in_trophy_top0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0880 + (sy_tt[4:0] * 14'd24) + {9'd0, sx_tt[4:0]};
        end else if (in_prof_top0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0400 + (sy_pt[4:0] * 14'd24) + {9'd0, sx_pt[4:0]};
        end else if (in_leg_bomb0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0640 + (sy_lb[4:0] * 14'd24) + {9'd0, sx_lb[4:0]};
        end else if (in_blast_quiz0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0BC0 + (sy_bq[4:0] * 14'd24) + {9'd0, sx_bq[4:0]};
        end else if (in_prof_win0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0000 + ({9'd0, sy_pw[4:0]} << 5) + {9'd0, sx_pw[4:0]};
        end else if (in_trophy_win0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0880 + (sy_tw[4:0] * 14'd24) + {9'd0, sx_tw[4:0]};
        end
    end

    // Stage 1 Registers
    reg [9:0] x1, y1;
    reg hs1, vs1, von1;
    reg [2:0] scr1;
    reg [7:0] static_ch1;
    reg [4:0] spr_idx1;
    reg spr_active1;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x1 <= 10'd0; y1 <= 10'd0;
            hs1 <= 1'b1; vs1 <= 1'b1; von1 <= 1'b0;
            scr1 <= 3'd1;
            static_ch1 <= 8'h20;
            spr_idx1 <= 5'd0;
            spr_active1 <= 1'b0;
        end else begin
            x1 <= x; y1 <= y;
            hs1 <= hs_in; vs1 <= vs_in; von1 <= video_on;
            scr1 <= scr_grp_w;
            static_ch1 <= ui_text_rom[text_addr0];
            spr_idx1 <= sprite_rom[spr_addr0];
            spr_active1 <= spr_active0;
        end
    end

    // -----------------------------------------------------------------------
    // Helper Functions (Zero-multiplier chamfer rounded boxes & 3D Block Blast shader)
    // -----------------------------------------------------------------------
    function in_rbox;
        input [9:0] px, py, x0, y0, x1b, y1b;
        input [3:0] r;
        reg [9:0] dx, dy;
        begin
            in_rbox = 1'b0;
            if (px >= x0 && px <= x1b && py >= y0 && py <= y1b) begin
                dx = ((px - x0) < (x1b - px)) ? (px - x0) : (x1b - px);
                dy = ((py - y0) < (y1b - py)) ? (py - y0) : (y1b - py);
                if ((dx + dy) >= {6'd0, r})
                    in_rbox = 1'b1;
            end
        end
    endfunction

    function in_rbox_edge;
        input [9:0] px, py, x0, y0, x1b, y1b;
        input [3:0] r;
        input [2:0] w;
        reg [9:0] dx, dy;
        begin
            in_rbox_edge = 1'b0;
            if (px >= x0 && px <= x1b && py >= y0 && py <= y1b) begin
                dx = ((px - x0) < (x1b - px)) ? (px - x0) : (x1b - px);
                dy = ((py - y0) < (y1b - py)) ? (py - y0) : (y1b - py);
                if ((dx + dy) >= {6'd0, r}) begin
                    if (dx < {7'd0, w} || dy < {7'd0, w} || (dx + dy) < ({6'd0, r} + {7'd0, w}))
                        in_rbox_edge = 1'b1;
                end
            end
        end
    endfunction

    function [11:0] spr_pal; input [4:0] idx;
        begin
            case (idx)
                5'd1:  spr_pal = 12'h112;
                5'd2:  spr_pal = 12'h235;
                5'd3:  spr_pal = 12'h569;
                5'd4:  spr_pal = 12'hfc9;
                5'd5:  spr_pal = 12'hd96;
                5'd6:  spr_pal = 12'hfff;
                5'd7:  spr_pal = 12'hbce;
                5'd8:  spr_pal = 12'hfd2;
                5'd9:  spr_pal = 12'hc80;
                5'd10: spr_pal = 12'hf34;
                5'd11: spr_pal = 12'h912;
                5'd12: spr_pal = 12'hf72;
                5'd13: spr_pal = 12'h7ef;
                5'd14: spr_pal = 12'h3af;
                5'd15: spr_pal = 12'h3e8;
                5'd16: spr_pal = 12'hffd;
                5'd17: spr_pal = 12'hcb9;
                5'd18: spr_pal = 12'he93;
                5'd19: spr_pal = 12'hc72;
                5'd20: spr_pal = 12'h679;
                5'd21: spr_pal = 12'h457;
                5'd22: spr_pal = 12'hea7;
                5'd23: spr_pal = 12'hb75;
                5'd24: spr_pal = 12'h943;
                5'd25: spr_pal = 12'h322;
                5'd26: spr_pal = 12'ha63;
                5'd27: spr_pal = 12'h741;
                5'd28: spr_pal = 12'h420;
                5'd29: spr_pal = 12'h185;
                5'd30: spr_pal = 12'h853;
                5'd31: spr_pal = 12'h89a;
                default: spr_pal = 12'h000;
            endcase
        end
    endfunction

    // Vibrant Block Blast jewel colors
    function [11:0] bb_base; input [2:0] c;
        begin
            case (c)
                3'd1: bb_base = 12'h2c7; // Emerald
                3'd2: bb_base = 12'he34; // Ruby
                3'd3: bb_base = 12'h2be; // Cyan
                3'd4: bb_base = 12'hf72; // Sunset Orange
                3'd5: bb_base = 12'hc4d; // Magenta
                3'd6: bb_base = 12'h37f; // Royal Blue
                3'd7: bb_base = 12'hfc1; // Gold
                default: bb_base = 12'h124;
            endcase
        end
    endfunction

    function [11:0] bb_light; input [2:0] c;
        begin
            case (c)
                3'd1: bb_light = 12'h6fb;
                3'd2: bb_light = 12'hf78;
                3'd3: bb_light = 12'h7ef;
                3'd4: bb_light = 12'hfb6;
                3'd5: bb_light = 12'hf8f;
                3'd6: bb_light = 12'h7af;
                3'd7: bb_light = 12'hff6;
                default: bb_light = 12'h236;
            endcase
        end
    endfunction

    function [11:0] bb_dark; input [2:0] c;
        begin
            case (c)
                3'd1: bb_dark = 12'h174;
                3'd2: bb_dark = 12'h912;
                3'd3: bb_dark = 12'h169;
                3'd4: bb_dark = 12'ha30;
                3'd5: bb_dark = 12'h718;
                3'd6: bb_dark = 12'h13a;
                3'd7: bb_dark = 12'hb70;
                default: bb_dark = 12'h013;
            endcase
        end
    endfunction

    // 3D beveled tile shader (for 32x32, 20x20, or 16x16 tiles)
    function [11:0] bb_tile;
        input [2:0] c;
        input [4:0] lx, ly;
        input [5:0] sz;
        input [2:0] bev;
        reg [5:0] lx6, ly6, invx, invy;
        begin
            lx6 = {1'b0, lx};
            ly6 = {1'b0, ly};
            invx = (sz - 6'd1) - lx6;
            invy = (sz - 6'd1) - ly6;
            if (lx6 == 6'd0 || ly6 == 6'd0 || lx6 == (sz - 6'd1) || ly6 == (sz - 6'd1))
                bb_tile = 12'h012;
            else if ((ly6 < {3'd0, bev} && lx6 <= invy) || (lx6 < {3'd0, bev} && ly6 < invx))
                bb_tile = bb_light(c);
            else if (ly6 >= (sz - {3'd0, bev}) || lx6 >= (sz - {3'd0, bev}))
                bb_tile = bb_dark(c);
            else if (lx6 >= {3'd0, bev} + 6'd1 && lx6 <= {3'd0, bev} + 6'd2 &&
                     ly6 >= {3'd0, bev} + 6'd1 && ly6 <= {3'd0, bev} + 6'd2)
                bb_tile = 12'hfff;
            else
                bb_tile = bb_base(c);
        end
    endfunction

    function diamond;
        input [9:0] px, py, cx, cy;
        input [2:0] rr;
        reg [9:0] dx, dy;
        begin
            dx = (px > cx) ? (px - cx) : (cx - px);
            dy = (py > cy) ? (py - cy) : (cy - py);
            diamond = ((dx + dy) <= {7'd0, rr});
        end
    endfunction

    function [7:0] adig; input [3:0] d;
        begin adig = (d < 4'd10) ? {4'h3, d} : 8'h3F; end
    endfunction

    function [7:0] gletter; input [2:0] g;
        begin
            case (g)
                3'd0: gletter = 8'h46; 3'd1: gletter = 8'h44;
                3'd2: gletter = 8'h43; 3'd3: gletter = 8'h42; 3'd4: gletter = 8'h41;
                default: gletter = 8'h3F;
            endcase
        end
    endfunction

    // -----------------------------------------------------------------------
    // Stage 1 BCD & Text Layer Overrides
    // -----------------------------------------------------------------------
    wire [3:0] sth, shu, ste, son;
    wire [3:0] mte, mon, ite, ion, rte, ron, qte, qon, bon;
    wire [3:0] nth, nhu, nte, non;
    bin2bcd u_score(.bin(score), .th(sth), .hu(shu), .te(ste), .on(son));
    bin2bcd u_move (.bin({8'd0, move_time}), .th(), .hu(), .te(mte), .on(mon));
    bin2bcd u_ice  (.bin({8'd0, ice_time}), .th(), .hu(), .te(ite), .on(ion));
    bin2bcd u_rot  (.bin({8'd0, rot_time}), .th(), .hu(), .te(rte), .on(ron));
    bin2bcd u_quiz (.bin({7'd0, quiz_time}), .th(), .hu(), .te(qte), .on(qon));
    bin2bcd u_bomb (.bin({10'd0, bomb_count}), .th(), .hu(), .te(), .on(bon));
    wire [13:0] next_th = (grade == 3'd0) ? 14'd150 :
                          (grade == 3'd1) ? 14'd400 :
                          (grade == 3'd2) ? 14'd750 : 14'd1200;
    bin2bcd u_next (.bin(next_th), .th(nth), .hu(nhu), .te(nte), .on(non));

    wire [13:0] cut_show_sc = (fx_phase >= 5'd16) ? cut_new_score : cut_old_score;
    wire [3:0] cth, chu, cte, con;
    bin2bcd u_cutsc (.bin(cut_show_sc), .th(cth), .hu(chu), .te(cte), .on(con));
    wire [13:0] cut_delta_sc = (cut_mode == 2'd1) ? (cut_new_score - cut_old_score) :
                               (cut_old_score >= cut_new_score) ? (cut_old_score - cut_new_score) : 14'd0;
    wire [3:0] dth, dhu, dte, don;
    bin2bcd u_cutdlt (.bin(cut_delta_sc), .th(dth), .hu(dhu), .te(dte), .on(don));

    wire [6:0] cc1 = x1[9:3];
    wire [4:0] cr1 = y1[8:4];
    wire [2:0] px1 = x1[2:0];
    wire [3:0] py1 = y1[3:0];

    wire is_cut1 = (screen == 5'd18) && (cut_mode != 2'd0);
    wire in_cut_card1 = is_cut1 && (x1 >= 10'd128 && x1 <= 10'd511 && y1 >= 10'd74 && y1 <= 10'd395);
    wire in_cut_mask1 = is_cut1 && (x1 >= 10'd118 && x1 <= 10'd519 && y1 >= 10'd70 && y1 <= 10'd403);

    wire has_ice = (|ice);
    wire is_info1      = (screen == 5'd19) && (grade != 3'd0);
    wire is_stuck1     = (screen == 5'd23);
    wire is_hammer1    = (screen == 5'd21);
    wire in_info_card1 = is_info1 && (x1 >= 10'd90 && x1 <= 10'd549 && y1 >= 10'd58 && y1 <= 10'd421);
    wire in_stuck_box1 = is_stuck1 && (x1 >= 10'd180 && x1 <= 10'd459 && y1 >= 10'd128 && y1 <= 10'd239);
    wire in_stuck_txt1 = is_stuck1 && (cr1 >= 5'd9 && cr1 <= 5'd13 && cc1 >= 7'd24 && cc1 <= 7'd55);
    // helper buttons in the STATUS panel (hit boxes in game_ctrl.v)
    wire in_hbtn_s = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd20, 10'd284, 10'd91, 10'd309, 4'd4);
    wire in_hbtn_h = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd96, 10'd284, 10'd167, 10'd309, 4'd4);
    wire hbtn_s_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd20, 10'd284, 10'd91, 10'd309, 4'd4, 3'd2);
    wire hbtn_h_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd96, 10'd284, 10'd167, 10'd309, 4'd4, 3'd2);

    // short fixed strings (index 0 = first character)
    localparam [8*20-1:0] STR_HAMMER = "HAMMER: PICK A CELL ";
    localparam [8*20-1:0] STR_STUCK  = "STUCK! USE A HELPER ";
    localparam [8*20-1:0] STR_AUTO   = "AUTO PLAY ON (SW7)  ";
    localparam [8*20-1:0] STR_INFO   = "GRADE ?  NEW RULES! ";
    function [7:0] str20; input [8*20-1:0] str; input [4:0] i;
        begin str20 = str[8*(19 - i) +: 8]; end
    endfunction
    wire rot_warn = (scr1 == 3'd0) && (grade == 3'd4) && (rot_time <= 6'd3) && (rot_time != 6'd0);

    function [7:0] ahex; input [3:0] d;
        begin ahex = (d < 4'd10) ? {4'h3, d} : (8'h41 + {4'd0, d - 4'd10}); end
    endfunction

    function [7:0] hid_ch;
        input [1:0] mode;
        input [3:0] idx; // 0..8 -> "MOUSE OK!" / "KEYBD OK!" / "Ws:XX CDn"
        input [3:0] st, cnt;
        input [7:0] lrx;
        input [1:0] lines;
        begin
            if (mode == 2'd0) begin
                case (idx)
                    4'd0: hid_ch = 8'h57; // W
                    4'd1: hid_ch = ahex(st);
                    4'd2: hid_ch = 8'h3A; // :
                    4'd3: hid_ch = ahex(lrx[7:4]);
                    4'd4: hid_ch = ahex(lrx[3:0]);
                    4'd5: hid_ch = 8'h20;
                    4'd6: hid_ch = lines[1] ? 8'h31 : 8'h30; // PS2_CLK
                    4'd7: hid_ch = lines[0] ? 8'h31 : 8'h30; // PS2_DATA
                    4'd8: hid_ch = ahex(cnt);
                    default: hid_ch = 8'h20;
                endcase
            end else begin
                case (idx)
                    4'd0: hid_ch = (mode == 2'd1) ? 8'h4D : 8'h4B; // M/K
                    4'd1: hid_ch = (mode == 2'd1) ? 8'h4F : 8'h45; // O/E
                    4'd2: hid_ch = (mode == 2'd1) ? 8'h55 : 8'h59; // U/Y
                    4'd3: hid_ch = (mode == 2'd1) ? 8'h53 : 8'h42; // S/B
                    4'd4: hid_ch = (mode == 2'd1) ? 8'h45 : 8'h44; // E/D
                    4'd5: hid_ch = 8'h20;
                    4'd6: hid_ch = 8'h4F; // O
                    4'd7: hid_ch = 8'h4B; // K
                    4'd8: hid_ch = 8'h21; // !
                    default: hid_ch = 8'h20;
                endcase
            end
        end
    endfunction

    reg [7:0] dyn_ch;
    always @(*) begin
        dyn_ch = static_ch1;
        case (scr1)
            3'd0: begin // PLAY (plus Cutscene overlay text when is_cut1)
                if (in_cut_mask1) dyn_ch = 8'h20;
                // Cutscene subtitle row 22 (y=352..367, cc=23..56) inside center Score box
                if (is_cut1 && cr1 == 5'd22 && cc1 >= 7'd23 && cc1 <= 7'd56) begin
                    if (cut_mode == 2'd1) begin
                        if (fx_phase < 5'd16) begin
                            // "GOOSE GRANTS POWER!  GRADE X -> Y " (cc=23..56)
                            case (cc1 - 7'd23)
                                7'd0:  dyn_ch = 8'h47; 7'd1:  dyn_ch = 8'h4F; 7'd2:  dyn_ch = 8'h4F;
                                7'd3:  dyn_ch = 8'h53; 7'd4:  dyn_ch = 8'h45; 7'd6:  dyn_ch = 8'h47;
                                7'd7:  dyn_ch = 8'h52; 7'd8:  dyn_ch = 8'h41; 7'd9:  dyn_ch = 8'h4E;
                                7'd10: dyn_ch = 8'h54; 7'd11: dyn_ch = 8'h53; 7'd13: dyn_ch = 8'h50;
                                7'd14: dyn_ch = 8'h4F; 7'd15: dyn_ch = 8'h57; 7'd16: dyn_ch = 8'h45;
                                7'd17: dyn_ch = 8'h52; 7'd18: dyn_ch = 8'h21;
                                7'd21: dyn_ch = 8'h47; 7'd22: dyn_ch = 8'h52; 7'd23: dyn_ch = 8'h41;
                                7'd24: dyn_ch = 8'h44; 7'd25: dyn_ch = 8'h45;
                                7'd27: dyn_ch = gletter(cut_old_grade);
                                7'd29: dyn_ch = 8'h2D; 7'd30: dyn_ch = 8'h3E;
                                7'd32: dyn_ch = gletter(cut_new_grade);
                                default: dyn_ch = 8'h20;
                            endcase
                        end else begin
                            // "POWER BOOST! +XXXX PTS  GRADE X>Y "
                            case (cc1 - 7'd23)
                                7'd0:  dyn_ch = 8'h50; 7'd1:  dyn_ch = 8'h4F; 7'd2:  dyn_ch = 8'h57;
                                7'd3:  dyn_ch = 8'h45; 7'd4:  dyn_ch = 8'h52; 7'd6:  dyn_ch = 8'h42;
                                7'd7:  dyn_ch = 8'h4F; 7'd8:  dyn_ch = 8'h4F; 7'd9:  dyn_ch = 8'h53;
                                7'd10: dyn_ch = 8'h54; 7'd11: dyn_ch = 8'h21;
                                7'd13: dyn_ch = 8'h2B; 7'd14: dyn_ch = adig(dth); 7'd15: dyn_ch = adig(dhu);
                                7'd16: dyn_ch = adig(dte); 7'd17: dyn_ch = adig(don);
                                7'd19: dyn_ch = 8'h50; 7'd20: dyn_ch = 8'h54; 7'd21: dyn_ch = 8'h53;
                                7'd24: dyn_ch = 8'h47; 7'd25: dyn_ch = 8'h52; 7'd26: dyn_ch = 8'h41;
                                7'd27: dyn_ch = 8'h44; 7'd28: dyn_ch = 8'h45;
                                7'd30: dyn_ch = gletter(cut_new_grade);
                                default: dyn_ch = 8'h20;
                            endcase
                        end
                    end else begin
                        if (fx_phase < 5'd16) begin
                            // "PPEEM SWINGS HIS CLUB! WATCH OUT! "
                            case (cc1 - 7'd23)
                                7'd0:  dyn_ch = 8'h50; 7'd1:  dyn_ch = 8'h50; 7'd2:  dyn_ch = 8'h45;
                                7'd3:  dyn_ch = 8'h45; 7'd4:  dyn_ch = 8'h4D; 7'd6:  dyn_ch = 8'h53;
                                7'd7:  dyn_ch = 8'h57; 7'd8:  dyn_ch = 8'h49; 7'd9:  dyn_ch = 8'h4E;
                                7'd10: dyn_ch = 8'h47; 7'd11: dyn_ch = 8'h53; 7'd13: dyn_ch = 8'h48;
                                7'd14: dyn_ch = 8'h49; 7'd15: dyn_ch = 8'h53; 7'd17: dyn_ch = 8'h43;
                                7'd18: dyn_ch = 8'h4C; 7'd19: dyn_ch = 8'h55; 7'd20: dyn_ch = 8'h42;
                                7'd21: dyn_ch = 8'h21;
                                7'd23: dyn_ch = 8'h57; 7'd24: dyn_ch = 8'h41; 7'd25: dyn_ch = 8'h54;
                                7'd26: dyn_ch = 8'h43; 7'd27: dyn_ch = 8'h48; 7'd29: dyn_ch = 8'h4F;
                                7'd30: dyn_ch = 8'h55; 7'd31: dyn_ch = 8'h54; 7'd32: dyn_ch = 8'h21;
                                default: dyn_ch = 8'h20;
                            endcase
                        end else begin
                            // "SMASH! -XXXX PTS   DEMOTE TO X!   "
                            case (cc1 - 7'd23)
                                7'd0:  dyn_ch = 8'h53; 7'd1:  dyn_ch = 8'h4D; 7'd2:  dyn_ch = 8'h41;
                                7'd3:  dyn_ch = 8'h53; 7'd4:  dyn_ch = 8'h48; 7'd5:  dyn_ch = 8'h21;
                                7'd7:  dyn_ch = 8'h2D; 7'd8:  dyn_ch = adig(dth); 7'd9:  dyn_ch = adig(dhu);
                                7'd10: dyn_ch = adig(dte); 7'd11: dyn_ch = adig(don);
                                7'd13: dyn_ch = 8'h50; 7'd14: dyn_ch = 8'h54; 7'd15: dyn_ch = 8'h53;
                                7'd18: dyn_ch = 8'h44; 7'd19: dyn_ch = 8'h45; 7'd20: dyn_ch = 8'h4D;
                                7'd21: dyn_ch = 8'h4F; 7'd22: dyn_ch = 8'h54; 7'd23: dyn_ch = 8'h45;
                                7'd25: dyn_ch = 8'h54; 7'd26: dyn_ch = 8'h4F;
                                7'd28: dyn_ch = gletter(cut_new_grade); 7'd29: dyn_ch = 8'h21;
                                default: dyn_ch = 8'h20;
                            endcase
                        end
                    end
                end
                // "YOU" under current grade box (boxes at cc=43,48,53,58,63)
                if (cr1 == 5'd2) begin
                    if (grade == 3'd0 && cc1 == 7'd42) dyn_ch = 8'h59;
                    if (grade == 3'd0 && cc1 == 7'd43) dyn_ch = 8'h4F;
                    if (grade == 3'd0 && cc1 == 7'd44) dyn_ch = 8'h55;
                    if (grade == 3'd1 && cc1 == 7'd47) dyn_ch = 8'h59;
                    if (grade == 3'd1 && cc1 == 7'd48) dyn_ch = 8'h4F;
                    if (grade == 3'd1 && cc1 == 7'd49) dyn_ch = 8'h55;
                    if (grade == 3'd2 && cc1 == 7'd52) dyn_ch = 8'h59;
                    if (grade == 3'd2 && cc1 == 7'd53) dyn_ch = 8'h4F;
                    if (grade == 3'd2 && cc1 == 7'd54) dyn_ch = 8'h55;
                    if (grade == 3'd3 && cc1 == 7'd57) dyn_ch = 8'h59;
                    if (grade == 3'd3 && cc1 == 7'd58) dyn_ch = 8'h4F;
                    if (grade == 3'd3 && cc1 == 7'd59) dyn_ch = 8'h55;
                    if (grade == 3'd4 && cc1 == 7'd62) dyn_ch = 8'h59;
                    if (grade == 3'd4 && cc1 == 7'd63) dyn_ch = 8'h4F;
                    if (grade == 3'd4 && cc1 == 7'd64) dyn_ch = 8'h55;
                end
                // Status values
                if (cr1 == 5'd5 && cc1 == 7'd10) dyn_ch = gletter(grade);
                if (cr1 == 5'd7) begin
                    if (grade < 3'd4) begin
                        case (cc1)
                            7'd9:  dyn_ch = gletter(grade + 3'd1);
                            7'd11: dyn_ch = 8'h41; // A
                            7'd12: dyn_ch = 8'h54; // T
                            7'd14: dyn_ch = adig(nth);
                            7'd15: dyn_ch = adig(nhu);
                            7'd16: dyn_ch = adig(nte);
                            7'd17: dyn_ch = adig(non);
                        endcase
                    end else begin
                        case (cc1)
                            7'd9:  dyn_ch = 8'h57; // W
                            7'd10: dyn_ch = 8'h49; // I
                            7'd11: dyn_ch = 8'h4E; // N
                            7'd14: dyn_ch = 8'h32;
                            7'd15: dyn_ch = 8'h30;
                            7'd16: dyn_ch = 8'h30;
                            7'd17: dyn_ch = 8'h30;
                        endcase
                    end
                end
                if (cr1 == 5'd9) begin
                    if (grade >= 3'd1) begin
                        if (cc1 == 7'd9)  dyn_ch = adig(mte);
                        if (cc1 == 7'd10) dyn_ch = adig(mon);
                        if (cc1 == 7'd11) dyn_ch = 8'h53; // S
                    end else begin
                        if (cc1 == 7'd9)  dyn_ch = 8'h4F;
                        if (cc1 == 7'd10) dyn_ch = 8'h46;
                        if (cc1 == 7'd11) dyn_ch = 8'h46;
                    end
                end
                if (cr1 == 5'd11) begin
                    if (bomb_active) begin
                        case (cc1)
                            7'd9:  dyn_ch = adig(bon);
                            7'd11: dyn_ch = 8'h4D;
                            7'd12: dyn_ch = 8'h4F;
                            7'd13: dyn_ch = 8'h56;
                            7'd14: dyn_ch = 8'h45;
                            7'd15: dyn_ch = 8'h53;
                        endcase
                    end else begin
                        case (cc1)
                            7'd9:  dyn_ch = 8'h4E;
                            7'd10: dyn_ch = 8'h4F;
                            7'd11: dyn_ch = 8'h4E;
                            7'd12: dyn_ch = 8'h45;
                        endcase
                    end
                end
                if (cr1 == 5'd13) begin
                    if (has_ice) begin
                        if (cc1 == 7'd9)  dyn_ch = adig(ite);
                        if (cc1 == 7'd10) dyn_ch = adig(ion);
                        if (cc1 == 7'd11) dyn_ch = 8'h53;
                    end else begin
                        if (cc1 == 7'd9)  dyn_ch = 8'h4E;
                        if (cc1 == 7'd10) dyn_ch = 8'h4F;
                        if (cc1 == 7'd11) dyn_ch = 8'h4E;
                        if (cc1 == 7'd12) dyn_ch = 8'h45;
                    end
                end
                if (cr1 == 5'd15) begin
                    if (grade == 3'd4) begin
                        if (cc1 == 7'd9)  dyn_ch = adig(rte);
                        if (cc1 == 7'd10) dyn_ch = adig(ron);
                        if (cc1 == 7'd11) dyn_ch = 8'h53;
                    end else begin
                        if (cc1 == 7'd9)  dyn_ch = 8'h4F;
                        if (cc1 == 7'd10) dyn_ch = 8'h46;
                        if (cc1 == 7'd11) dyn_ch = 8'h46;
                    end
                end
                if (cr1 == 5'd17) begin
                    if (rot_warn) begin
                        case (cc1)
                            7'd3:  dyn_ch = 8'h52; // R
                            7'd4:  dyn_ch = 8'h4F; // O
                            7'd5:  dyn_ch = 8'h54; // T
                            7'd6:  dyn_ch = 8'h41; // A
                            7'd7:  dyn_ch = 8'h54; // T
                            7'd8:  dyn_ch = 8'h45; // E
                            7'd9:  dyn_ch = 8'h20;
                            7'd10: dyn_ch = 8'h49; // I
                            7'd11: dyn_ch = 8'h4E; // N
                            7'd12: dyn_ch = 8'h20;
                            7'd13: dyn_ch = adig(ron);
                            7'd14: dyn_ch = 8'h53; // S
                            7'd15: dyn_ch = 8'h21; // !
                        endcase
                    end else if (ice_blocking) begin
                        case (cc1)
                            7'd3:  dyn_ch = 8'h49; // I
                            7'd4:  dyn_ch = 8'h43; // C
                            7'd5:  dyn_ch = 8'h45; // E
                            7'd6:  dyn_ch = 8'h20;
                            7'd7:  dyn_ch = 8'h48; // H
                            7'd8:  dyn_ch = 8'h4F; // O
                            7'd9:  dyn_ch = 8'h4C; // L
                            7'd10: dyn_ch = 8'h44; // D
                            7'd11: dyn_ch = 8'h53; // S
                            7'd12: dyn_ch = 8'h20;
                            7'd13: dyn_ch = 8'h4C; // L
                            7'd14: dyn_ch = 8'h49; // I
                            7'd15: dyn_ch = 8'h4E; // N
                            7'd16: dyn_ch = 8'h45; // E
                            7'd17: dyn_ch = 8'h21; // !
                        endcase
                    end else begin
                        case (cc1)
                            7'd3:  dyn_ch = 8'h47; // G
                            7'd4:  dyn_ch = 8'h4F; // O
                            7'd5:  dyn_ch = 8'h41; // A
                            7'd6:  dyn_ch = 8'h4C; // L
                            7'd7:  dyn_ch = 8'h3A; // :
                            7'd8:  dyn_ch = 8'h20;
                            7'd9:  dyn_ch = 8'h32;
                            7'd10: dyn_ch = 8'h30;
                            7'd11: dyn_ch = 8'h30;
                            7'd12: dyn_ch = 8'h30;
                            7'd13: dyn_ch = 8'h20;
                            7'd14: dyn_ch = 8'h50; // P
                            7'd15: dyn_ch = 8'h54; // T
                            7'd16: dyn_ch = 8'h53; // S
                        endcase
                    end
                end
                // USB HID status label (row 22, cc=6..14 -> x=48..119, clear of tray x=144)
                if (cr1 == 5'd22 && cc1 >= 7'd6 && cc1 <= 7'd14) begin
                    dyn_ch = hid_ch(hid_mode, cc1 - 7'd6, hid_dbg_st, hid_dbg_cnt, hid_dbg_rx, hid_dbg_lines);
                end
                // Tray labels (row 28)
                if (cr1 == 5'd28) begin
                    if (slot_used[0] && cc1 >= 7'd23 && cc1 <= 7'd28) begin
                        case (cc1)
                            7'd23: dyn_ch = 8'h20; 7'd24: dyn_ch = 8'h55; 7'd25: dyn_ch = 8'h53;
                            7'd26: dyn_ch = 8'h45; 7'd27: dyn_ch = 8'h44; 7'd28: dyn_ch = 8'h20;
                        endcase
                    end else if (!slot_used[0] && sel_sw == 2'd0) begin
                        if (cc1 == 7'd21 || cc1 == 7'd30) dyn_ch = 8'h2A; // *
                    end
                    if (slot_used[1] && cc1 >= 7'd37 && cc1 <= 7'd42) begin
                        case (cc1)
                            7'd37: dyn_ch = 8'h20; 7'd38: dyn_ch = 8'h55; 7'd39: dyn_ch = 8'h53;
                            7'd40: dyn_ch = 8'h45; 7'd41: dyn_ch = 8'h44; 7'd42: dyn_ch = 8'h20;
                        endcase
                    end else if (!slot_used[1] && sel_sw == 2'd1) begin
                        if (cc1 == 7'd35 || cc1 == 7'd44) dyn_ch = 8'h2A;
                    end
                    if (slot_used[2] && cc1 >= 7'd51 && cc1 <= 7'd56) begin
                        case (cc1)
                            7'd51: dyn_ch = 8'h20; 7'd52: dyn_ch = 8'h55; 7'd53: dyn_ch = 8'h53;
                            7'd54: dyn_ch = 8'h45; 7'd55: dyn_ch = 8'h44; 7'd56: dyn_ch = 8'h20;
                        endcase
                    end else if (!slot_used[2] && sel_sw == 2'd2) begin
                        if (cc1 == 7'd49 || cc1 == 7'd58) dyn_ch = 8'h2A;
                    end
                end
            end
            3'd1: begin // START
                if (cr1 == 5'd10 && cc1 == 7'd41) dyn_ch = gletter(grade);
                if (cr1 == 5'd24 && cc1 >= 7'd39 && cc1 <= 7'd47)
                    dyn_ch = hid_ch(hid_mode, cc1 - 7'd39, hid_dbg_st, hid_dbg_cnt, hid_dbg_rx, hid_dbg_lines);
            end
            3'd2: begin // QUIZ
                if (cr1 == 5'd1 && cc1 == 7'd72) dyn_ch = gletter(grade);
                if (cr1 == 5'd16) begin
                    if (cc1 == 7'd52) dyn_ch = {7'd0, qans[3]} + 8'h30;
                    if (cc1 == 7'd53) dyn_ch = {7'd0, qans[2]} + 8'h30;
                    if (cc1 == 7'd54) dyn_ch = {7'd0, qans[1]} + 8'h30;
                    if (cc1 == 7'd55) dyn_ch = {7'd0, qans[0]} + 8'h30;
                end
                if (cr1 == 5'd18) begin
                    if (cc1 == 7'd44) dyn_ch = adig(qte);
                    if (cc1 == 7'd45) dyn_ch = adig(qon);
                end
                if (cr1 == 5'd23) begin
                    if (cc1 == 7'd53) dyn_ch = gletter(grade);
                    if (cc1 == 7'd58) dyn_ch = gletter((grade > 3'd0) ? (grade - 3'd1) : 3'd0);
                end
            end
            3'd3: begin // GAME OVER
                if (cr1 == 5'd13 && cc1 == 7'd46) dyn_ch = gletter(final_grade);
                if (cr1 == 5'd15) begin
                    if (cc1 == 7'd44) dyn_ch = adig(sth);
                    if (cc1 == 7'd45) dyn_ch = adig(shu);
                    if (cc1 == 7'd46) dyn_ch = adig(ste);
                    if (cc1 == 7'd47) dyn_ch = adig(son);
                end
            end
            3'd4: begin // WIN
                if (cr1 == 5'd16) begin
                    if (cc1 == 7'd44) dyn_ch = adig(sth);
                    if (cc1 == 7'd45) dyn_ch = adig(shu);
                    if (cc1 == 7'd46) dyn_ch = adig(ste);
                    if (cc1 == 7'd47) dyn_ch = adig(son);
                end
            end
        endcase
    end

    // Helper counters, hammer / stuck messages, auto play label, info card and stuck box text
    reg [7:0] txt_ch;
    always @(*) begin
        txt_ch = dyn_ch;
        if (scr1 == 3'd0) begin
            if (cr1 == 5'd18) begin
                case (cc1)
                    7'd4:  txt_ch = 8'h53; 7'd5: txt_ch = 8'h48; 7'd6: txt_ch = 8'h55; 7'd7: txt_ch = 8'h46; // SHUF
                    7'd8:  txt_ch = 8'h3A; 7'd9: txt_ch = {6'd12, shuf_cnt};                                // :n
                    7'd13: txt_ch = 8'h48; 7'd14: txt_ch = 8'h41; 7'd15: txt_ch = 8'h4D; 7'd16: txt_ch = 8'h52; // HAMR
                    7'd17: txt_ch = 8'h3A; 7'd18: txt_ch = {6'd12, ham_cnt};
                    default: ;
                endcase
            end
            if (cr1 == 5'd17 && cc1 >= 7'd3 && cc1 <= 7'd21 && (is_hammer1 || is_stuck1))
                txt_ch = str20(is_hammer1 ? STR_HAMMER : STR_STUCK, cc1 - 7'd3);
            if (cr1 == 5'd22 && cc1 >= 7'd2 && cc1 <= 7'd19 && auto_on)
                txt_ch = str20(STR_AUTO, cc1 - 7'd2);
            if (in_info_card1) txt_ch = static_ch1;
            if (in_stuck_txt1) txt_ch = static_ch1;
        end
    end

    wire [7:0] fbits;
    font_rom u_font(.ch(txt_ch), .row(py1), .bits(fbits));
    wire text_pix = fbits[3'd7 - px1];

    // -----------------------------------------------------------------------
    // Headline 2x Text (SCORE / ROAD TO A / LOGIC QUIZ / GAME OVER / YOU GOT AN A!)
    // -----------------------------------------------------------------------
    wire [9:0] yb = (y1 >= 10'd12) ? (y1 - 10'd12) : 10'd0;
    wire br_ok = (y1 >= 10'd12) && (yb[9:5] < 5'd15);
    wire [3:0] br1 = yb[8:5];
    wire [5:0] bc1 = x1[9:4];
    wire [3:0] hrow = yb[4:1];
    wire [2:0] hcol = x1[3:1];

    reg [7:0] hch;
    always @(*) begin
        hch = 8'h20;
        case (scr1)
            3'd0: begin
                if (br1 == 4'd0) begin
                    case (bc1)
                        6'd3:  hch = 8'h53; // S
                        6'd4:  hch = 8'h43; // C
                        6'd5:  hch = 8'h4F; // O
                        6'd6:  hch = 8'h52; // R
                        6'd7:  hch = 8'h45; // E
                        6'd9:  hch = adig(sth);
                        6'd10: hch = adig(shu);
                        6'd11: hch = adig(ste);
                        6'd12: hch = adig(son);
                    endcase
                end else if (is_cut1 && br1 == 4'd2) begin
                    // Cutscene Top Banner (y=76..107): "GRADE UP! X > Y" or "DEMOTED! X > Y"
                    if (cut_mode == 2'd1) begin
                        case (bc1)
                            6'd13: hch = 8'h47; 6'd14: hch = 8'h52; 6'd15: hch = 8'h41;
                            6'd16: hch = 8'h44; 6'd17: hch = 8'h45; 6'd19: hch = 8'h55;
                            6'd20: hch = 8'h50; 6'd21: hch = 8'h21;
                            6'd23: hch = gletter(cut_old_grade);
                            6'd25: hch = 8'h3E;
                            6'd27: hch = gletter(cut_new_grade);
                        endcase
                    end else begin
                        case (bc1)
                            6'd13: hch = 8'h44; 6'd14: hch = 8'h45; 6'd15: hch = 8'h4D;
                            6'd16: hch = 8'h4F; 6'd17: hch = 8'h54; 6'd18: hch = 8'h45;
                            6'd19: hch = 8'h44; 6'd20: hch = 8'h21;
                            6'd22: hch = gletter(cut_old_grade);
                            6'd24: hch = 8'h3E;
                            6'd26: hch = gletter(cut_new_grade);
                        endcase
                    end
                end else if (is_info1 && br1 == 4'd2 && bc1 >= 6'd11 && bc1 <= 6'd29) begin
                    // Info card title: "GRADE X  NEW RULES!"
                    hch = (bc1 == 6'd17) ? gletter(grade) : str20(STR_INFO, bc1 - 6'd11);
                end else if (is_cut1 && br1 == 4'd9) begin
                    // Cutscene Center Big Score (y=300..331): "SCORE XXXX" (+ delta sign after phase 16)
                    case (bc1)
                        6'd13: hch = 8'h53; 6'd14: hch = 8'h43; 6'd15: hch = 8'h4F;
                        6'd16: hch = 8'h52; 6'd17: hch = 8'h45;
                        6'd19: hch = adig(cth); 6'd20: hch = adig(chu);
                        6'd21: hch = adig(cte); 6'd22: hch = adig(con);
                        6'd24: hch = (fx_phase >= 5'd16) ? ((cut_mode == 2'd1) ? 8'h2B : 8'h2D) : 8'h20;
                        6'd25: hch = (fx_phase >= 5'd16) ? 8'h21 : 8'h20;
                    endcase
                end
            end
            3'd1: if (br1 == 4'd2) begin
                case (bc1)
                    6'd15: hch = 8'h52; // R
                    6'd16: hch = 8'h4F; // O
                    6'd17: hch = 8'h41; // A
                    6'd18: hch = 8'h44; // D
                    6'd20: hch = 8'h54; // T
                    6'd21: hch = 8'h4F; // O
                    6'd23: hch = 8'h41; // A
                endcase
            end
            3'd2: begin
                if (br1 == 4'd0) begin
                    case (bc1)
                        6'd1:  hch = 8'h53; 6'd2:  hch = 8'h43; 6'd3:  hch = 8'h4F;
                        6'd4:  hch = 8'h52; 6'd5:  hch = 8'h45;
                        6'd7:  hch = adig(sth); 6'd8: hch = adig(shu);
                        6'd9:  hch = adig(ste); 6'd10: hch = adig(son);
                    endcase
                end
                if (br1 == 4'd3) begin
                    // "LOGIC QUIZ!" centered bc=15..25
                    case (bc1)
                        6'd15: hch = 8'h4C; 6'd16: hch = 8'h4F; 6'd17: hch = 8'h47;
                        6'd18: hch = 8'h49; 6'd19: hch = 8'h43;
                        6'd21: hch = 8'h51; 6'd22: hch = 8'h55; 6'd23: hch = 8'h49;
                        6'd24: hch = 8'h5A; 6'd25: hch = 8'h21;
                    endcase
                end
                if (br1 == 4'd5) begin
                    // "1011 XOR 0110 = ?" centered bc=11..27
                    case (bc1)
                        6'd11: hch = {7'd0, qa[3]} + 8'h30;
                        6'd12: hch = {7'd0, qa[2]} + 8'h30;
                        6'd13: hch = {7'd0, qa[1]} + 8'h30;
                        6'd14: hch = {7'd0, qa[0]} + 8'h30;
                        6'd16: hch = (qop == 2'd0) ? 8'h41 : (qop == 2'd1) ? 8'h4F : (qop == 2'd2) ? 8'h58 : 8'h41;
                        6'd17: hch = (qop == 2'd0) ? 8'h4E : (qop == 2'd1) ? 8'h52 : (qop == 2'd2) ? 8'h4F : 8'h44;
                        6'd18: hch = (qop == 2'd0) ? 8'h44 : (qop == 2'd1) ? 8'h20 : (qop == 2'd2) ? 8'h52 : 8'h44;
                        6'd20: hch = {7'd0, qb[3]} + 8'h30;
                        6'd21: hch = {7'd0, qb[2]} + 8'h30;
                        6'd22: hch = {7'd0, qb[1]} + 8'h30;
                        6'd23: hch = {7'd0, qb[0]} + 8'h30;
                        6'd25: hch = 8'h3D;
                        6'd27: hch = 8'h3F;
                    endcase
                end
            end
            3'd3: if (br1 == 4'd4) begin
                case (bc1)
                    6'd15: hch = 8'h47; 6'd16: hch = 8'h41; 6'd17: hch = 8'h4D;
                    6'd18: hch = 8'h45; 6'd20: hch = 8'h4F; 6'd21: hch = 8'h56;
                    6'd22: hch = 8'h45; 6'd23: hch = 8'h52;
                endcase
            end
            3'd4: if (br1 == 4'd3) begin
                case (bc1)
                    6'd13: hch = 8'h59; 6'd14: hch = 8'h4F; 6'd15: hch = 8'h55;
                    6'd17: hch = 8'h47; 6'd18: hch = 8'h4F; 6'd19: hch = 8'h54;
                    6'd21: hch = 8'h41; 6'd22: hch = 8'h4E;
                    6'd24: hch = 8'h41; 6'd25: hch = 8'h21;
                endcase
            end
        endcase
    end

    wire [7:0] hbits;
    font_rom u_hfont(.ch(hch), .row(hrow), .bits(hbits));
    wire head_pix = br_ok && hbits[3'd7 - hcol];

    // Bomb cell countdown digit (inside 24x24 bomb sphere on board)
    wire inb1 = (x1 >= 10'd192 && x1 < 10'd448 && y1 >= 10'd64 && y1 < 10'd320);
    wire [2:0] bcol1 = x1[9:5] - 3'd6;
    wire [2:0] brow1 = y1[9:5] - 3'd2;
    wire [5:0] cell_id1 = {brow1, bcol1};
    wire [4:0] cx1 = x1[4:0];
    wire [4:0] cy1 = y1[4:0];
    wire bomb_cell1 = (scr1 == 3'd0) && inb1 && bomb_active && (cell_id1 == bomb_pos);
    wire [7:0] bdig_ch = {4'h3, bomb_count};
    wire [3:0] bdig_row = cy1 - 5'd11;
    wire [2:0] bdig_col = cx1 - 5'd12;
    wire [7:0] bdig_bits;
    font_rom u_bfont(.ch(bdig_ch), .row(bdig_row), .bits(bdig_bits));
    wire bomb_dig_pix = bomb_cell1 && (cx1 >= 5'd12 && cx1 < 5'd20 && cy1 >= 5'd11 && cy1 < 5'd27) &&
                        bdig_bits[3'd7 - bdig_col];

    // -----------------------------------------------------------------------
    // Geometry & Layer Composition (Stage 1 -> Stage 2)
    // -----------------------------------------------------------------------
    // Deep Block Blast Navy Gradient Background
    wire [3:0] bg_band = y1[8:5];
    wire [11:0] bb_bg = {4'd2, 4'd3 + {2'b00, bg_band[3:2]}, 4'd7 + {1'b0, bg_band[3:1]}} -
                        ((x1[4:0] == y1[4:0]) ? 12'h011 : 12'h000);

    // Play screen panels
    wire in_top_bar    = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd8, 10'd6, 10'd631, 10'd50, 4'd6);
    wire top_border    = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd8, 10'd6, 10'd631, 10'd50, 4'd6, 3'd2);

    wire in_stat_sh    = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd18, 10'd68, 10'd178, 10'd322, 4'd6);
    wire in_stat       = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd14, 10'd64, 10'd174, 10'd318, 4'd6);
    wire stat_border   = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd14, 10'd64, 10'd174, 10'd318, 4'd6, 3'd2);

    wire in_leg_sh     = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd468, 10'd68, 10'd628, 10'd322, 4'd6);
    wire in_leg        = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd464, 10'd64, 10'd624, 10'd318, 4'd6);
    wire leg_border    = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd464, 10'd64, 10'd624, 10'd318, 4'd6, 3'd2);

    wire in_board_sh   = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd188, 10'd60, 10'd457, 10'd329, 4'd6);
    wire in_board_frm  = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd184, 10'd56, 10'd453, 10'd325, 4'd6);
    wire board_frm_bd  = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd184, 10'd56, 10'd453, 10'd325, 4'd6, 3'd3);

    // Journey bar boxes (F, D, C, B, A at cc=43,48,53,58,63 -> x0=334,374,414,454,494)
    wire [2:0] jbox_i = (x1 < 10'd370) ? 3'd0 : (x1 < 10'd410) ? 3'd1 :
                        (x1 < 10'd450) ? 3'd2 : (x1 < 10'd490) ? 3'd3 : 3'd4;
    wire [9:0] jx0 = 10'd334 + ({7'd0, jbox_i} * 10'd40);
    wire in_jbox = (scr1 == 3'd0) && (x1 >= 10'd334 && x1 < 10'd522) &&
                   in_rbox(x1, y1, jx0, 10'd11, jx0 + 10'd27, 10'd34, 4'd4);
    wire jbox_bd = (scr1 == 3'd0) && (x1 >= 10'd334 && x1 < 10'd522) &&
                   in_rbox_edge(x1, y1, jx0, 10'd11, jx0 + 10'd27, 10'd34, 4'd4, 3'd2);
    wire in_jlink = (scr1 == 3'd0) && (y1 >= 10'd21 && y1 <= 10'd23) &&
                    ((x1 >= 10'd362 && x1 < 10'd374) || (x1 >= 10'd402 && x1 < 10'd414) ||
                     (x1 >= 10'd442 && x1 < 10'd454) || (x1 >= 10'd482 && x1 < 10'd494) ||
                     (x1 >= 10'd522 && x1 < 10'd544 && !x1[2]));

    // Status bars (move timer bar at y=162..167, ice timer bar at y=226..231)
    wire move_bar_bg = (scr1 == 3'd0) && (x1 >= 10'd24 && x1 < 10'd164 && y1 >= 10'd162 && y1 <= 10'd167);
    wire [9:0] move_bar_w = {4'd0, move_time} * 10'd7; // max 20*7 = 140
    wire move_bar_fg = move_bar_bg && (grade >= 3'd1) && ((x1 - 10'd24) < move_bar_w);

    wire ice_bar_bg = (scr1 == 3'd0) && (x1 >= 10'd24 && x1 < 10'd144 && y1 >= 10'd226 && y1 <= 10'd231);
    wire [9:0] ice_bar_w = {4'd0, ice_time} * 10'd3; // max 40*3 = 120
    wire ice_bar_fg = ice_bar_bg && has_ice && ((x1 - 10'd24) < ice_bar_w);

    // Legend mini 20x20 icons matching actual board cells (Ice frost, Green/Red translucent Ghosts)
    wire in_leg_ice   = (scr1 == 3'd0) && (x1 >= 10'd474 && x1 < 10'd494 && y1 >= 10'd86  && y1 < 10'd106);
    wire in_leg_green = (scr1 == 3'd0) && (x1 >= 10'd474 && x1 < 10'd494 && y1 >= 10'd178 && y1 < 10'd198);
    wire in_leg_red   = (scr1 == 3'd0) && (x1 >= 10'd474 && x1 < 10'd494 && y1 >= 10'd226 && y1 < 10'd246);

    // Board cells & Clear/Prediction FX math
    wire [2:0] cidx1 = color[cell_id1 * 3 +: 3];
    wire occ_cell1   = occupied[cell_id1];
    wire ice_cell1   = ice[cell_id1];
    wire sel_none    = (sel_sw == 2'd3);
    wire sel_used    = sel_none ? 1'b1 : slot_used[sel_sw];
    wire ghost_show  = (screen == 5'd1) && !sel_none && !sel_used;
    wire ghost_cell1 = ghost_mask[cell_id1] && ghost_show;
    wire pred_cell1  = ghost_show && ghost_fits && pred_clear_mask[cell_id1];
    wire any_pred    = ghost_show && ghost_fits && (|pred_clear_mask);
    wire fx_cell1    = (screen == 5'd17) && fx_clear_mask[cell_id1];
    wire [4:0] dx_c  = (cx1 >= 5'd16) ? (cx1 - 5'd16) : (5'd15 - cx1);
    wire [4:0] dy_c  = (cy1 >= 5'd16) ? (cy1 - 5'd16) : (5'd15 - cy1);
    wire [4:0] rad_c = (dx_c > dy_c) ? dx_c : dy_c;
    wire [4:0] keep_r = 5'd15 - {1'b0, fx_phase[3:0]};
    wire [1:0] neon_sel = anim_cnt[4:3] + brow1[1:0] + bcol1[1:0];
    wire [11:0] pred_neon = (neon_sel == 2'd0) ? 12'h5ff :
                            (neon_sel == 2'd1) ? 12'hfe4 :
                            (neon_sel == 2'd2) ? 12'hf6e : 12'h6fb;
    wire cursor_cell1 = (screen == 5'd1) && (cell_id1 == {cursor_row, cursor_col});
    wire cursor_bracket = cursor_cell1 &&
                          ((cx1 < 5'd8 || cx1 > 5'd23) && (cy1 < 5'd3 || cy1 > 5'd28) ||
                           (cy1 < 5'd8 || cy1 > 5'd23) && (cx1 < 5'd3 || cx1 > 5'd28));

    // Tray dock & 3 centered slots (x=160, 272, 384; y=346..441)
    wire in_tray_sh   = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd148, 10'd340, 10'd499, 10'd470, 4'd8);
    wire in_tray_dock = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd144, 10'd336, 10'd495, 10'd466, 4'd8);
    wire tray_dock_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd144, 10'd336, 10'd495, 10'd466, 4'd8, 3'd2);

    wire [1:0] slot1 = (x1 < 10'd264) ? 2'd0 : (x1 < 10'd376) ? 2'd1 : 2'd2;
    wire [9:0] sx0 = (slot1 == 2'd0) ? 10'd160 : (slot1 == 2'd1) ? 10'd272 : 10'd384;
    wire in_slot = (scr1 == 3'd0) && in_rbox(x1, y1, sx0, 10'd346, sx0 + 10'd95, 10'd441, 4'd6);
    wire slot_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, sx0, 10'd346, sx0 + 10'd95, 10'd441, 4'd6, 3'd2);
    wire slot_sel = (sel_sw == slot1) && !slot_used[slot1];
    wire slot_off = slot_used[slot1];

    wire [24:0] tmask = (slot1 == 2'd0) ? tray_mask0 : (slot1 == 2'd1) ? tray_mask1 : tray_mask2;
    wire [2:0]  tcol  = (slot1 == 2'd0) ? tray_color0 : (slot1 == 2'd1) ? tray_color1 : tray_color2;
    wire [2:0]  tw    = (slot1 == 2'd0) ? tray_w0 : (slot1 == 2'd1) ? tray_w1 : tray_w2;
    wire [2:0]  th    = (slot1 == 2'd0) ? tray_h0 : (slot1 == 2'd1) ? tray_h1 : tray_h2;
    wire [6:0]  tox   = 7'd48 - {1'b0, tw, 3'd0};
    wire [6:0]  toy   = 7'd48 - {1'b0, th, 3'd0};
    wire [9:0]  sx_l  = x1 - sx0;
    wire [9:0]  sy_l  = y1 - 10'd346;
    wire in_tshape_box = in_slot && !slot_off && !(dragging && slot1 == drag_slot) &&
                         (sx_l >= {3'd0, tox}) && (sx_l < ({3'd0, tox} + {3'd0, tw, 4'd0})) &&
                         (sy_l >= {3'd0, toy}) && (sy_l < ({3'd0, toy} + {3'd0, th, 4'd0}));
    wire [9:0] tsx_rel = sx_l - {3'd0, tox};
    wire [9:0] tsy_rel = sy_l - {3'd0, toy};
    wire [4:0] tidx = tsy_rel[6:4] * 5'd5 + tsx_rel[6:4];
    wire tray_tile_on = in_tshape_box && tmask[tidx];

    // Floating full-size 32x32 piece attached to mouse cursor during drag-and-drop
    wire [24:0] dmask = (drag_slot == 2'd0) ? tray_mask0 : (drag_slot == 2'd1) ? tray_mask1 : tray_mask2;
    wire [2:0]  dcol  = (drag_slot == 2'd0) ? tray_color0 : (drag_slot == 2'd1) ? tray_color1 : tray_color2;
    wire [2:0]  dw    = (drag_slot == 2'd0) ? tray_w0 : (drag_slot == 2'd1) ? tray_w1 : tray_w2;
    wire [2:0]  dh    = (drag_slot == 2'd0) ? tray_h0 : (drag_slot == 2'd1) ? tray_h1 : tray_h2;
    wire signed [10:0] fx0 = $signed({1'b0, mouse_x}) - $signed({4'd0, dw, 4'd0});
    wire signed [10:0] fy0 = $signed({1'b0, mouse_y}) - $signed({4'd0, dh, 4'd0});
    wire signed [10:0] fdx = $signed({1'b0, x1}) - fx0;
    wire signed [10:0] fdy = $signed({1'b0, y1}) - fy0;
    wire in_drag_box = (scr1 == 3'd0) && dragging && !slot_used[drag_slot] &&
                       (fdx >= 11'sd0) && (fdx < $signed({3'd0, dw, 5'd0})) &&
                       (fdy >= 11'sd0) && (fdy < $signed({3'd0, dh, 5'd0}));
    wire [4:0] drag_idx = fdy[7:5] * 5'd5 + fdx[7:5];
    wire drag_tile_on = in_drag_box && dmask[drag_idx];

    // Classic 12x16 arrow cursor bitmap (00=transparent, 01=outline, 10=white fill)
    function [1:0] cursor_bmp;
        input [3:0] cx;
        input [3:0] cy;
        reg [11:0] bd_row, fill_row;
        begin
            case (cy)
                4'd0:  begin bd_row = 12'b100000000000; fill_row = 12'b000000000000; end
                4'd1:  begin bd_row = 12'b110000000000; fill_row = 12'b000000000000; end
                4'd2:  begin bd_row = 12'b101000000000; fill_row = 12'b010000000000; end
                4'd3:  begin bd_row = 12'b100100000000; fill_row = 12'b011000000000; end
                4'd4:  begin bd_row = 12'b100010000000; fill_row = 12'b011100000000; end
                4'd5:  begin bd_row = 12'b100001000000; fill_row = 12'b011110000000; end
                4'd6:  begin bd_row = 12'b100000100000; fill_row = 12'b011111000000; end
                4'd7:  begin bd_row = 12'b100000010000; fill_row = 12'b011111100000; end
                4'd8:  begin bd_row = 12'b100000001000; fill_row = 12'b011111110000; end
                4'd9:  begin bd_row = 12'b100000000100; fill_row = 12'b011111111000; end
                4'd10: begin bd_row = 12'b100000111100; fill_row = 12'b011111000000; end
                4'd11: begin bd_row = 12'b100100100000; fill_row = 12'b011011000000; end
                4'd12: begin bd_row = 12'b101010010000; fill_row = 12'b010001100000; end
                4'd13: begin bd_row = 12'b110010010000; fill_row = 12'b000001100000; end
                4'd14: begin bd_row = 12'b100001001000; fill_row = 12'b000000110000; end
                4'd15: begin bd_row = 12'b000001111000; fill_row = 12'b000000000000; end
            endcase
            if (fill_row[4'd11 - cx]) cursor_bmp = 2'b10;
            else if (bd_row[4'd11 - cx]) cursor_bmp = 2'b01;
            else cursor_bmp = 2'b00;
        end
    endfunction

    wire [10:0] cdx = {1'b0, x1} - {1'b0, mouse_x};
    wire [10:0] cdy = {1'b0, y1} - {1'b0, mouse_y};
    wire in_cursor_box = mouse_active && (x1 >= mouse_x) && (y1 >= mouse_y) &&
                         (cdx < 11'd12) && (cdy < 11'd16);
    wire [1:0] cursor_px = in_cursor_box ? cursor_bmp(cdx[3:0], cdy[3:0]) : 2'b00;

    // START screen card & decorative floating mini-blocks
    wire in_start_sh = (scr1 == 3'd1) && in_rbox(x1, y1, 10'd86, 10'd54, 10'd565, 10'd442, 4'd10);
    wire in_start    = (scr1 == 3'd1) && in_rbox(x1, y1, 10'd80, 10'd48, 10'd559, 10'd436, 4'd10);
    wire start_bd    = (scr1 == 3'd1) && in_rbox_edge(x1, y1, 10'd80, 10'd48, 10'd559, 10'd436, 4'd10, 3'd3);
    wire start_cta   = (scr1 == 3'd1) && in_rbox(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd6);
    wire start_cta_bd = (scr1 == 3'd1) && in_rbox_edge(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd6, 3'd2);

    // Decorative 16x16 floating Block Blast shapes on START borders
    reg dec_on;
    reg [2:0] dec_col;
    reg [3:0] dec_lx, dec_ly;
    always @(*) begin
        dec_on = 1'b0; dec_col = 3'd0; dec_lx = 4'd0; dec_ly = 4'd0;
        if (scr1 == 3'd1) begin
            // Top-left L-shape (x=24..55, y=64..111)
            if ((x1 >= 24 && x1 < 40 && y1 >= 64 && y1 < 112) ||
                (x1 >= 40 && x1 < 56 && y1 >= 96 && y1 < 112)) begin
                dec_on = 1'b1; dec_col = 3'd4; dec_lx = x1[3:0] - 4'd8; dec_ly = y1[3:0];
            end
            // Bottom-left 2x2 square (x=24..55, y=320..351)
            else if (x1 >= 24 && x1 < 56 && y1 >= 320 && y1 < 352) begin
                dec_on = 1'b1; dec_col = 3'd1; dec_lx = x1[3:0] - 4'd8; dec_ly = y1[3:0];
            end
            // Top-right T-shape (x=576..623, y=80..111)
            else if ((x1 >= 576 && x1 < 624 && y1 >= 80 && y1 < 96) ||
                     (x1 >= 592 && x1 < 608 && y1 >= 96 && y1 < 112)) begin
                dec_on = 1'b1; dec_col = 3'd5; dec_lx = x1[3:0]; dec_ly = y1[3:0];
            end
            // Bottom-right 1x3 bar (x=592..607, y=304..351)
            else if (x1 >= 592 && x1 < 608 && y1 >= 304 && y1 < 352) begin
                dec_on = 1'b1; dec_col = 3'd3; dec_lx = x1[3:0]; dec_ly = y1[3:0];
            end
        end
    end

    // QUIZ screen panels + 4 visual switches
    wire in_quiz_sh = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd102, 10'd86, 10'd549, 10'd406, 4'd10);
    wire in_quiz    = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd96, 10'd80, 10'd543, 10'd400, 4'd10);
    wire quiz_bd    = (scr1 == 3'd2) && in_rbox_edge(x1, y1, 10'd96, 10'd80, 10'd543, 10'd400, 4'd10, 3'd3);
    wire quiz_hdr   = in_quiz && (y1 < 10'd142);
    wire quiz_bar_bg = in_quiz && (x1 >= 10'd136 && x1 < 10'd504 && y1 >= 10'd312 && y1 <= 10'd322);
    wire [9:0] qbar_w = {3'd0, quiz_time} * 10'd24; // 15*24 = 360
    wire quiz_bar_fg = quiz_bar_bg && ((x1 - 10'd136) < qbar_w);
    wire quiz_cta    = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd6);
    wire quiz_cta_bd = (scr1 == 3'd2) && in_rbox_edge(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd6, 3'd2);
    wire in_gbadge  = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd520, 10'd10, 10'd591, 10'd38, 4'd4);
    wire gbadge_bd  = (scr1 == 3'd2) && in_rbox_edge(x1, y1, 10'd520, 10'd10, 10'd591, 10'd38, 4'd4, 3'd2);

    // 4 visual switches (x=264, 296, 328, 360; y=218..245)
    wire [1:0] sw_i = (x1 < 10'd292) ? 2'd0 : (x1 < 10'd324) ? 2'd1 : (x1 < 10'd356) ? 2'd2 : 2'd3;
    wire [9:0] sw_x0 = 10'd264 + ({8'd0, sw_i} << 5);
    wire in_sw_vis = (scr1 == 3'd2) && (x1 >= 10'd264 && x1 < 10'd380 && y1 >= 10'd218 && y1 <= 10'd245) &&
                     (x1 < sw_x0 + 10'd20);
    wire sw_bd     = in_sw_vis && (x1 == sw_x0 || x1 == sw_x0 + 10'd19 || y1 == 10'd218 || y1 == 10'd245);
    wire sw_is_on  = qans[2'd3 - sw_i];
    wire sw_knob   = in_sw_vis && (x1 >= sw_x0 + 10'd3 && x1 <= sw_x0 + 10'd16) &&
                     (sw_is_on ? (y1 >= 10'd221 && y1 <= 10'd230) : (y1 >= 10'd233 && y1 <= 10'd242));

    // GAME OVER & WIN panels (header flush to border, zero gap!)
    wire in_over_sh = (scr1 == 3'd3) && in_rbox(x1, y1, 10'd146, 10'd118, 10'd505, 10'd350, 4'd10);
    wire in_over    = (scr1 == 3'd3) && in_rbox(x1, y1, 10'd140, 10'd112, 10'd499, 10'd344, 4'd10);
    wire over_bd    = (scr1 == 3'd3) && in_rbox_edge(x1, y1, 10'd140, 10'd112, 10'd499, 10'd344, 4'd10, 3'd3);
    wire over_hdr   = in_over && (y1 < 10'd184);

    wire in_win_sh  = (scr1 == 3'd4) && in_rbox(x1, y1, 10'd118, 10'd94, 10'd533, 10'd370, 4'd10);
    wire in_win     = (scr1 == 3'd4) && in_rbox(x1, y1, 10'd112, 10'd88, 10'd527, 10'd364, 4'd10);
    wire win_bd     = (scr1 == 3'd4) && in_rbox_edge(x1, y1, 10'd112, 10'd88, 10'd527, 10'd364, 4'd10, 3'd3);
    wire win_hdr    = in_win && (y1 < 10'd154);

    wire win_stars_a = (scr1 == 3'd4) && !in_win && (
                       diamond(x1, y1, 10'd56,  10'd72,  3'd5) ||
                       diamond(x1, y1, 10'd72,  10'd384, 3'd5) ||
                       diamond(x1, y1, 10'd180, 10'd42,  3'd4));
    wire win_stars_b = (scr1 == 3'd4) && !in_win && (
                       diamond(x1, y1, 10'd584, 10'd92,  3'd6) ||
                       diamond(x1, y1, 10'd568, 10'd368, 3'd6) ||
                       diamond(x1, y1, 10'd460, 10'd424, 3'd4));

    // Cutscene Modal Geometry, Aura, Energy Beam & Club Smash Impact (Stage 2)
    wire in_cut_sh       = is_cut1 && in_rbox(x1, y1, 10'd134, 10'd80,  10'd517, 10'd401, 4'd10);
    wire in_cut_box      = in_cut_card1 && in_rbox(x1, y1, 10'd128, 10'd74, 10'd511, 10'd395, 4'd10);
    wire cut_bd          = in_cut_card1 && in_rbox_edge(x1, y1, 10'd128, 10'd74, 10'd511, 10'd395, 4'd10, 3'd3);
    wire cut_hdr         = in_cut_box && (y1 < 10'd114);
    wire in_cut_scorebox = is_cut1 && in_rbox(x1, y1, 10'd160, 10'd286, 10'd479, 10'd376, 4'd8);
    wire cut_score_bd    = is_cut1 && in_rbox_edge(x1, y1, 10'd160, 10'd286, 10'd479, 10'd376, 4'd8, 3'd2);

    // Goose Power Aura + Golden Energy Beam toward center score
    wire [9:0] gd_x = (x1 > 10'd320) ? (x1 - 10'd320) : (10'd320 - x1);
    wire [9:0] gd_y = (y1 > 10'd190) ? (y1 - 10'd190) : (10'd190 - y1);
    wire [10:0] g_dist = {1'b0, gd_x} + {1'b0, gd_y};
    wire [9:0] aura_r1 = 10'd44 + ({7'd0, fx_phase[2:0]} << 3);
    wire [9:0] aura_r2 = 10'd24 + ({7'd0, fx_phase[2:0]} << 2);
    wire cut_goose_aura = is_cut1 && (cut_mode == 2'd1) && in_cut_box && !cut_hdr && !in_cut_scorebox &&
                          ((g_dist >= aura_r1 && g_dist <= aura_r1 + 10'd8) ||
                           (g_dist >= aura_r2 && g_dist <= aura_r2 + 10'd6));
    wire cut_goose_beam = is_cut1 && (cut_mode == 2'd1) && (fx_phase >= 5'd10) &&
                          (y1 >= 10'd236 && y1 < 10'd286) && (gd_x <= 10'd24);

    // PPeem Club Impact Starburst at (236, 272) when smash lands (fx_phase >= 16)
    wire [9:0] imp_dx = (x1 > 10'd236) ? (x1 - 10'd236) : (10'd236 - x1);
    wire [9:0] imp_dy = (y1 > 10'd272) ? (y1 - 10'd272) : (10'd272 - y1);
    wire cut_smash_hit  = is_cut1 && (cut_mode == 2'd2) && (fx_phase >= 5'd16 && fx_phase < 5'd28) &&
                          ((imp_dx + imp_dy <= 10'd30) ||
                           (imp_dx <= 10'd3 && imp_dy <= 10'd38) ||
                           (imp_dy <= 10'd3 && imp_dx <= 10'd38) ||
                           (imp_dx == imp_dy && imp_dx <= 10'd24));
    wire cut_smash_core = cut_smash_hit && (imp_dx + imp_dy <= 10'd12);

    // Final RGB mux
    reg [11:0] rgb;
    always @(*) begin
        rgb = bb_bg;

        if (scr1 == 3'd3) begin
            rgb = (x1[4:0] == y1[4:0]) ? 12'h212 : 12'h312;
        end else if (scr1 == 3'd4) begin
            rgb = {4'd2, 4'd4 + {2'b00, bg_band[3:2]}, 4'd9 + {2'b00, bg_band[3:2]}};
            if (win_stars_a) rgb = anim_cnt[4] ? 12'hf8d : 12'hfe4;
            if (win_stars_b) rgb = anim_cnt[4] ? 12'hfe4 : 12'hf8d;
        end

        // START screen
        if (scr1 == 3'd1) begin
            if (dec_on) rgb = bb_tile(dec_col, {1'b0, dec_lx}, {1'b0, dec_ly}, 6'd16, 3'd2);
            if (in_start_sh) rgb = 12'h012;
            if (in_start)    rgb = start_bd ? 12'h48f : 12'h125;
            if (in_start && x1 >= 10'd220 && x1 <= 10'd419 && y1 >= 10'd113 && y1 <= 10'd116)
                rgb = 12'hfc2; // gold title underline
            if (start_cta)   rgb = start_cta_bd ? 12'hff8 : (anim_cnt[4] ? 12'h2a6 : 12'h2c7);
        end

        // PLAY screen
        if (scr1 == 3'd0) begin
            if (in_top_bar) rgb = top_border ? 12'h36b : 12'h125;
            if (in_jlink)   rgb = 12'h58d;
            if (in_jbox) begin
                if (jbox_bd) rgb = (jbox_i == grade) ? 12'hff8 : 12'h47b;
                else if (jbox_i < grade)  rgb = 12'h296;
                else if (jbox_i == grade) rgb = 12'h37f;
                else rgb = 12'h124;
            end

            if (in_stat_sh) rgb = 12'h012;
            if (in_stat) begin
                if (stat_border) rgb = 12'h36b;
                else if (y1 < 10'd80) rgb = 12'h248;
                else rgb = 12'h125;
            end
            if (move_bar_bg) rgb = move_bar_fg ? ((move_time <= 6'd5) ? 12'hf44 : 12'h3d8) : 12'h013;
            if (ice_bar_bg)  rgb = ice_bar_fg  ? 12'h6ef : 12'h013;
            // helper buttons: green when available, gold border while the hammer is active
            if (in_hbtn_s) rgb = hbtn_s_bd ? ((shuf_cnt != 2'd0) ? 12'h4f9 : 12'h36b) : ((shuf_cnt != 2'd0) ? 12'h174 : 12'h124);
            if (in_hbtn_h) rgb = hbtn_h_bd ? (is_hammer1 ? (anim_cnt[3] ? 12'hfc2 : 12'hf44) : (ham_cnt != 2'd0) ? 12'h4f9 : 12'h36b)
                                           : ((ham_cnt != 2'd0) ? 12'h174 : 12'h124);

            if (in_leg_sh) rgb = 12'h012;
            if (in_leg) begin
                if (leg_border) rgb = 12'h36b;
                else if (y1 < 10'd80) rgb = 12'h248;
                else rgb = 12'h125;
            end
            if (in_leg_ice) begin
                rgb = bb_tile(3'd3, x1 - 10'd474, y1 - 10'd86, 6'd20, 3'd2);
                if ((x1 - 10'd474) <= 10'd1 || (x1 - 10'd474) >= 10'd18 ||
                    (y1 - 10'd86) <= 10'd1  || (y1 - 10'd86) >= 10'd18)
                    rgb = 12'h9ef;
                else if (((x1 - 10'd474) + (y1 - 10'd86)) == 10'd7 ||
                         ((x1 - 10'd474) + (y1 - 10'd86)) == 10'd8 ||
                         ((x1 - 10'd474) + (y1 - 10'd86)) == 10'd30 ||
                         ((x1 - 10'd474) + (y1 - 10'd86)) == 10'd31)
                    rgb = 12'hcff;
            end
            if (in_leg_green) begin
                rgb = 12'h124;
                if ((x1 - 10'd474) <= 10'd1 || (x1 - 10'd474) >= 10'd18 ||
                    (y1 - 10'd178) <= 10'd1 || (y1 - 10'd178) >= 10'd18)
                    rgb = 12'h4f9;
                else if (x1[0] ^ y1[0])
                    rgb = 12'h3a6;
            end
            if (in_leg_red) begin
                rgb = 12'h124;
                if ((x1 - 10'd474) <= 10'd1 || (x1 - 10'd474) >= 10'd18 ||
                    (y1 - 10'd226) <= 10'd1 || (y1 - 10'd226) >= 10'd18)
                    rgb = 12'hf45;
                else if (x1[0] ^ y1[0])
                    rgb = 12'ha23;
            end

            if (in_board_sh)  rgb = 12'h012;
            if (in_board_frm) begin
                if (board_frm_bd)
                    rgb = (screen == 5'd17) ? (fx_phase[1] ? 12'hfff : 12'h5ff) :
                          any_pred ? (anim_cnt[3] ? 12'hfe4 : 12'h5ff) :
                          rot_warn ? (anim_cnt[3] ? 12'hf44 : 12'hfc2) : 12'h47c;
                else rgb = 12'h113;
            end

            if (inb1) begin
                // Recessed dark navy well for empty cell
                if (cx1 == 5'd0 || cy1 == 5'd0) rgb = 12'h012;
                else if (cx1 == 5'd1 || cy1 == 5'd1) rgb = 12'h113;
                else if (cx1 == 5'd31 || cy1 == 5'd31) rgb = 12'h236;
                else rgb = 12'h124;

                if (occ_cell1)
                    rgb = bb_tile(cidx1, cx1, cy1, 6'd32, 3'd3);

                // Frosted ice crystal overlay preserving underlying color
                if (ice_cell1) begin
                    if (cx1 <= 5'd2 || cx1 >= 5'd29 || cy1 <= 5'd2 || cy1 >= 5'd29)
                        rgb = 12'h9ef;
                    else if ((cx1 + cy1) == 6'd12 || (cx1 + cy1) == 6'd13 ||
                             (cx1 + cy1) == 6'd49 || (cx1 + cy1) == 6'd50)
                        rgb = 12'hcff;
                end

                // Ice 2: thick double frost frame with a cross (needs two line clears)
                if (ice2[cell_id1]) begin
                    if (cx1 <= 5'd3 || cx1 >= 5'd28 || cy1 <= 5'd3 || cy1 >= 5'd28)
                        rgb = 12'hdff;
                    else if (cx1 == 5'd6 || cx1 == 5'd25 || cy1 == 5'd6 || cy1 == 5'd25)
                        rgb = 12'h9ef;
                    else if ((cx1 == cy1 || cx1 + cy1 == 6'd31) && cx1 > 5'd6 && cx1 < 5'd25)
                        rgb = 12'hbef;
                end

                // Hammer target
                if (is_hammer1 && cell_id1 == {cursor_row, cursor_col}) begin
                    if (cx1 <= 5'd2 || cx1 >= 5'd29 || cy1 <= 5'd2 || cy1 >= 5'd29)
                        rgb = anim_cnt[3] ? 12'hf44 : 12'hfc2;
                    else if ((cx1 == cy1 || cx1 + cy1 == 6'd31 || cx1 + 5'd1 == cy1 || cx1 + cy1 == 6'd32))
                        rgb = 12'hf44;
                end

                // Bomb danger highlight behind sprite
                if (bomb_cell1 && (cx1 >= 5'd2 && cx1 <= 5'd29 && cy1 >= 5'd2 && cy1 <= 5'd29)) begin
                    if (bomb_count <= 4'd2 && anim_cnt[4]) rgb = 12'h912;
                end

                // Ghost preview (outline + translucent dither)
                if (ghost_cell1) begin
                    if (cx1 <= 5'd2 || cx1 >= 5'd29 || cy1 <= 5'd2 || cy1 >= 5'd29)
                        rgb = ghost_fits ? 12'h4f9 : 12'hf45;
                    else if (x1[0] ^ y1[0])
                        rgb = ghost_fits ? 12'h3a6 : 12'ha23;
                end

                // Block Blast anticipated clear neon aurora & sparkle aura (while hovering valid fit!)
                if (pred_cell1) begin
                    if (cx1 <= 5'd2 || cx1 >= 5'd29 || cy1 <= 5'd2 || cy1 >= 5'd29)
                        rgb = pred_neon;
                    else if ((cx1 + cy1) == {1'b0, anim_cnt[4:0]} ||
                             (cx1 == 5'd4 && cy1 == 5'd4))
                        rgb = 12'hfff;
                    else if (!occ_cell1 && (x1[0] ^ y1[0]))
                        rgb = 12'h7ef;
                end

                // Line clear flash & shrink-dissolve animation (S_CLEAR_FX = 5'd17)
                if (fx_cell1) begin
                    if (!fx_phase[4]) begin
                        // Flash & pulse phase (0..15)
                        if (!fx_phase[1]) begin
                            if (rad_c >= 5'd12)      rgb = 12'h5ff;
                            else if (rad_c >= 5'd8)  rgb = 12'hfe5;
                            else                     rgb = 12'hfff;
                        end else if (rad_c >= 5'd13) begin
                            rgb = 12'hfe4;
                        end
                    end else begin
                        // Shrink inward & burst particles dissolve phase (16..31)
                        if (cx1 == 5'd0 || cy1 == 5'd0) rgb = 12'h012;
                        else if (cx1 == 5'd1 || cy1 == 5'd1) rgb = 12'h113;
                        else if (cx1 == 5'd31 || cy1 == 5'd31) rgb = 12'h236;
                        else rgb = 12'h124;

                        if (rad_c <= keep_r) begin
                            if (rad_c == keep_r)
                                rgb = fx_phase[0] ? 12'hfff : 12'h5ff;
                            else
                                rgb = fx_phase[2] ? 12'hfe6 : bb_light(cidx1);
                        end else if ((dx_c == dy_c) && (dx_c >= keep_r + 5'd1) && (dx_c <= keep_r + 5'd3)) begin
                            rgb = fx_phase[0] ? 12'hfff : 12'hfc2;
                        end
                    end
                end

                // Golden cursor corner brackets
                if (cursor_bracket)
                    rgb = 12'hfe3;
            end

            // Bottom tray
            if (in_tray_sh)   rgb = 12'h012;
            if (in_tray_dock) rgb = tray_dock_bd ? 12'h36b : 12'h125;
            if (in_slot) begin
                if (slot_off)      rgb = slot_bd ? 12'h235 : 12'h113;
                else if (slot_sel) rgb = slot_bd ? 12'hfc2 : 12'h248;
                else               rgb = slot_bd ? 12'h47b : 12'h136;
            end
            if (tray_tile_on)
                rgb = bb_tile(tcol, {1'b0, tsx_rel[3:0]}, {1'b0, tsy_rel[3:0]}, 6'd16, 3'd2);
        end

        // QUIZ screen
        if (scr1 == 3'd2) begin
            if (in_top_bar || (y1 >= 10'd6 && y1 <= 10'd50 && x1 >= 10'd8 && x1 <= 10'd631 &&
                in_rbox(x1, y1, 10'd8, 10'd6, 10'd631, 10'd50, 4'd6)))
                rgb = in_rbox_edge(x1, y1, 10'd8, 10'd6, 10'd631, 10'd50, 4'd6, 3'd2) ? 12'h47b : 12'h125;
            if (in_gbadge) rgb = gbadge_bd ? 12'hfc2 : 12'h248;
            if (in_quiz_sh) rgb = 12'h012;
            if (in_quiz) begin
                if (quiz_bd) rgb = 12'he45;
                else if (quiz_hdr) rgb = (y1 >= 10'd140) ? 12'he45 : 12'h512;
                else rgb = 12'h125;
            end
            if (in_sw_vis) begin
                if (sw_bd) rgb = 12'h012;
                else if (sw_knob) rgb = 12'hfff;
                else rgb = sw_is_on ? 12'h295 : 12'h346;
            end
            if (quiz_bar_bg) rgb = quiz_bar_fg ? ((quiz_time > 7'd5) ? 12'h3d8 : 12'he45) : 12'h013;
            if (quiz_cta)    rgb = quiz_cta_bd ? 12'hff8 : 12'h295;
        end

        // GAME OVER screen
        if (scr1 == 3'd3) begin
            if (in_over_sh) rgb = 12'h101;
            if (in_over) begin
                if (over_bd) rgb = 12'he45;
                else if (over_hdr) rgb = (y1 >= 10'd182) ? 12'he45 : 12'h512;
                else rgb = 12'h124;
            end
        end

        // WIN screen
        if (scr1 == 3'd4) begin
            if (in_win_sh) rgb = 12'h013;
            if (in_win) begin
                if (win_bd) rgb = 12'hfc2;
                else if (win_hdr) rgb = (y1 >= 10'd152) ? 12'hfc2 : 12'h25a;
                else rgb = 12'h137;
            end
        end

        // Cutscene Modal Overlay (Grade Up = Goose Power! / Demoted = PPeem Club Smash!)
        if (is_cut1) begin
            if (in_cut_sh) rgb = 12'h001;
            if (in_cut_box) begin
                if (cut_bd) begin
                    rgb = (cut_mode == 2'd1) ? (fx_phase[1] ? 12'hfe4 : 12'h5ff) :
                                               (fx_phase[1] ? 12'hf34 : 12'hf82);
                end else if (cut_hdr) begin
                    if (y1 >= 10'd111)
                        rgb = (cut_mode == 2'd1) ? 12'hfe4 : 12'hf44;
                    else
                        rgb = (cut_mode == 2'd1) ? 12'hb70 : 12'h712;
                end else begin
                    rgb = (cut_mode == 2'd1) ? 12'h126 : 12'h212;
                end
            end
            if (cut_goose_aura) rgb = fx_phase[0] ? 12'hfe4 : 12'h5ff;
            if (cut_goose_beam) rgb = (gd_x < 10'd14) ? 12'hff8 : 12'h5ff;
            if (in_cut_scorebox) begin
                if (cut_score_bd)
                    rgb = (fx_phase >= 5'd16) ? ((cut_mode == 2'd1) ? 12'h3e8 : 12'hf44) : 12'h47b;
                else if (fx_phase >= 5'd16 && fx_phase <= 5'd20)
                    rgb = (cut_mode == 2'd1) ? 12'h143 : 12'h511;
                else
                    rgb = 12'h013;
            end
        end

        // Info card: what is new at this grade (state 19)
        if (is_info1) begin
            if (in_rbox(x1, y1, 10'd102, 10'd70, 10'd549, 10'd421, 4'd8)) rgb = 12'h001;
            if (in_rbox(x1, y1, 10'd96, 10'd64, 10'd543, 10'd415, 4'd8)) begin
                if (in_rbox_edge(x1, y1, 10'd96, 10'd64, 10'd543, 10'd415, 4'd8, 3'd3)) rgb = 12'hfc2;
                else if (y1 < 10'd110) rgb = 12'h248;
                else rgb = 12'h126;
            end
        end
        // No moves left: helper prompt over the board (state 23)
        if (is_stuck1) begin
            if (in_rbox(x1, y1, 10'd186, 10'd134, 10'd459, 10'd239, 4'd6)) rgb = 12'h001;
            if (in_rbox(x1, y1, 10'd180, 10'd128, 10'd453, 10'd233, 4'd6)) begin
                if (in_rbox_edge(x1, y1, 10'd180, 10'd128, 10'd453, 10'd233, 4'd6, 3'd3)) rgb = anim_cnt[3] ? 12'hf44 : 12'hfc2;
                else rgb = 12'h212;
            end
        end

        // Pixel-art sprites
        if (spr_active1 && spr_idx1 != 5'd0)
            rgb = spr_pal(spr_idx1);

        // Impact starburst on top of smash point
        if (cut_smash_core) rgb = 12'hfff;
        else if (cut_smash_hit) rgb = fx_phase[0] ? 12'hfe4 : 12'hf62;

        // Bomb countdown digit on top of bomb sprite
        if (bomb_dig_pix && !in_cut_card1 && !in_info_card1 && !in_stuck_box1)
            rgb = (bomb_count <= 4'd2 && anim_cnt[4]) ? 12'hff4 : 12'hfff;

        // Text overlays
        if (text_pix && scr1 != 3'd5) begin
            if (in_info_card1)
                rgb = (cr1 == 5'd7) ? 12'hfc2 : (cr1 == 5'd22) ? (anim_cnt[4] ? 12'h4f9 : 12'hfff) : 12'hfff;
            else if (in_stuck_txt1)
                rgb = (cr1 == 5'd9) ? 12'hf66 : 12'hfff;
            else if (scr1 == 3'd0 && cr1 == 5'd17 && cc1 < 7'd24 && (is_hammer1 || is_stuck1))
                rgb = anim_cnt[3] ? 12'hf55 : 12'hfc2;
            else if (scr1 == 3'd0 && cr1 == 5'd22 && cc1 < 7'd20 && auto_on)
                rgb = 12'hfc2;
            else if (is_cut1 && cr1 == 5'd22 && cc1 >= 7'd23 && cc1 <= 7'd56)
                rgb = (fx_phase >= 5'd16) ? ((cut_mode == 2'd1) ? 12'h5fa : 12'hf88) : 12'hff8;
            else if (scr1 == 3'd0 && cr1 == 5'd17 && cc1 < 7'd24 && rot_warn)
                rgb = anim_cnt[3] ? 12'hf55 : 12'hfc2;
            else if (scr1 == 3'd0 && cr1 == 5'd17 && cc1 < 7'd24 && ice_blocking)
                rgb = 12'h7ef;
            else if ((scr1 == 3'd1 && cr1 == 5'd24) || (scr1 == 3'd0 && cr1 == 5'd22 && cc1 < 7'd20))
                rgb = (hid_mode == 2'd1) ? 12'h4f9 : (hid_mode == 2'd2) ? 12'h6ef : 12'h9ab;
            else if (scr1 == 3'd1 && start_cta)
                rgb = 12'hfff;
            else
                rgb = 12'heef;
        end
        if (head_pix) begin
            if (is_cut1 && br1 == 4'd2) rgb = 12'hfff;
            else if (is_info1 && br1 == 4'd2) rgb = 12'hfe4;
            else if (is_cut1 && br1 == 4'd9)
                rgb = (fx_phase >= 5'd16) ? ((cut_mode == 2'd1) ? 12'h4f9 : 12'hf55) : 12'hfe4;
            else if (scr1 == 3'd4 || scr1 == 3'd1) rgb = 12'hfd4;
            else if (scr1 == 3'd3) rgb = 12'hf77;
            else rgb = 12'hfff;
        end

        // Floating dragged piece sits cleanly above UI before pointer cursor
        if (drag_tile_on)
            rgb = bb_tile(dcol, fdx[4:0], fdy[4:0], 6'd32, 3'd3);

        // Mouse arrow cursor overlay (topmost)
        if (cursor_px == 2'b01) rgb = 12'h012;
        else if (cursor_px == 2'b10) rgb = 12'hfff;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vga_r <= 4'd0; vga_g <= 4'd0; vga_b <= 4'd0;
            hs_out <= 1'b1; vs_out <= 1'b1;
        end else begin
            hs_out <= hs1;
            vs_out <= vs1;
            vga_r <= von1 ? rgb[11:8] : 4'd0;
            vga_g <= von1 ? rgb[7:4]  : 4'd0;
            vga_b <= von1 ? rgb[3:0]  : 4'd0;
        end
    end
endmodule
