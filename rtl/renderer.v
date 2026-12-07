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
    // -----------------------------------------------------------------------
    // Page transitions (frame based): the START cover slides up off the desk,
    // the QUIZ / GAME OVER / WIN sheets slide in from the bottom, the QUIZ sheet slides back down afterwards.
    // Pixels on the moving page are drawn as that screen at a shifted y (ye),
    // the rest as the screen underneath. Armed after the first frame.
    // -----------------------------------------------------------------------
    function [2:0] grp_of; input [4:0] s;
        begin
            grp_of = (s == 5'd13) ? 3'd1 : (s == 5'd6) ? 3'd2 :
                     (s == 5'd14) ? 3'd3 : (s == 5'd15) ? 3'd4 : 3'd0;
        end
    endfunction
    wire [2:0] grp_in   = grp_of(screen);
    wire       frame_tk = (x == 10'd0) && (y == 10'd480);    // once per frame, in vertical blank
    reg  [2:0] grp_prev;
    reg  [4:0] scr_prev, tr_base_code;
    reg  [1:0] tr_mode;      // 0 none, 1 cover up (START->PLAY), 2 sheet in (PLAY->QUIZ/OVER/WIN), 3 quiz out (QUIZ->PLAY)
    reg  [8:0] tr_off;       // distance travelled, 0..480 px
    reg        tr_armed;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            grp_prev <= 3'd1; scr_prev <= 5'd13; tr_base_code <= 5'd1;
            tr_mode <= 2'd0; tr_off <= 9'd0; tr_armed <= 1'b0;
        end else begin
            grp_prev <= grp_in;
            scr_prev <= screen;
            if (frame_tk) tr_armed <= 1'b1;
            if (tr_armed && grp_in != grp_prev) begin
                tr_off       <= 9'd0;
                tr_base_code <= scr_prev;
                if (grp_prev == 3'd1 && grp_in == 3'd0)      tr_mode <= 2'd1;
                else if (grp_prev == 3'd0 && (grp_in == 3'd2 || grp_in == 3'd3 || grp_in == 3'd4))
                                                             tr_mode <= 2'd2;   // QUIZ, GAME OVER, WIN slide in
                else if (grp_prev == 3'd2 && grp_in == 3'd0) tr_mode <= 2'd3;
                else                                         tr_mode <= 2'd0;
            end else if (frame_tk && tr_mode != 2'd0) begin
                if (tr_off >= 9'd476) begin
                    tr_mode <= 2'd0; tr_off <= 9'd0;
                end else
                    tr_off <= tr_off + 9'd2 + ((9'd480 - tr_off) >> 3);   // fast start, soft landing
            end
        end
    end
    // The page position only depends on the row, so it is worked out at the end of each line for the
    // next line (x = 799) and registered: no extra logic on the pixel path. Without a slide, y and
    // screen are used directly (testbenches that drive x / y freely see the old behaviour).
    wire [9:0] tr_o   = {1'b0, tr_off};
    wire [9:0] tr_top = 10'd480 - tr_o;
    wire [9:0] y_nx   = (y >= 10'd524) ? 10'd0 : (y + 10'd1);
    wire tr_ov_nx = (tr_mode == 2'd1) ? ((y_nx + tr_o) < 10'd480) :
                    (tr_mode == 2'd2) ? (y_nx >= tr_top) :
                    (tr_mode == 2'd3) ? (y_nx >= tr_o) : 1'b0;
    wire [9:0] ye_nx = !tr_ov_nx ? y_nx : (tr_mode == 2'd1) ? (y_nx + tr_o) :
                       (tr_mode == 2'd2) ? (y_nx - tr_top) : (y_nx - tr_o);
    reg  [9:0] ye_r;
    reg  [4:0] scr_e_r;
    reg        tr_edge_r, tr_band_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ye_r <= 10'd0; scr_e_r <= 5'd13; tr_edge_r <= 1'b0; tr_band_r <= 1'b0;
        end else if (x == 10'd799) begin
            ye_r      <= ye_nx;
            scr_e_r   <= tr_ov_nx ? ((tr_mode == 2'd1) ? 5'd13 : (tr_mode == 2'd3) ? 5'd6 : screen) :
                         (tr_mode == 2'd2) ? tr_base_code : screen;
            // page edge line and a soft shadow on the screen underneath
            tr_edge_r <= tr_ov_nx && (((tr_mode == 2'd1) && (ye_nx == 10'd479)) || ((tr_mode != 2'd1) && (ye_nx == 10'd0)));
            tr_band_r <= !tr_ov_nx && (tr_mode != 2'd0) && (y_nx < 10'd480) &&
                         (((tr_mode == 2'd1) && (y_nx < 10'd486 - tr_o)) ||
                          ((tr_mode == 2'd2) && (y_nx + 10'd5 >= tr_top)) ||
                          ((tr_mode == 2'd3) && (y_nx + 10'd5 >= tr_o)));
        end
    end
    wire       tr_on    = (tr_mode != 2'd0);
    wire [9:0] ye       = tr_on ? ye_r : y;
    wire [4:0] scr_e    = tr_on ? scr_e_r : screen;
    wire       tr_edge0 = tr_on && tr_edge_r;
    wire       tr_band0 = tr_on && tr_band_r;

    // Screen group mapping: 0=PLAY, 1=START, 2=QUIZ, 3=OVER, 4=WIN
    wire [2:0] scr_grp_w = (scr_e == 5'd13) ? 3'd1 :
                           (scr_e == 5'd6)  ? 3'd2 :
                           (scr_e == 5'd14) ? 3'd3 :
                           (scr_e == 5'd15) ? 3'd4 : 3'd0;

    // -----------------------------------------------------------------------
    // BRAM ROMs (Stage 0 -> Stage 1 synchronous read)
    // -----------------------------------------------------------------------
    (* rom_style = "block" *) reg [7:0] ui_text_rom [0:32767];
    (* rom_style = "block" *) reg [4:0] sprite_rom  [0:16383];
    initial begin
        $readmemh("ui_text_rom.mem", ui_text_rom);
        $readmemh("sprite_rom.mem", sprite_rom);
    end

    // Stage 0 address computation
    wire [6:0] cc0 = x[9:3];
    wire [4:0] cr0 = ye[8:4];
    wire [13:0] scr_base0 = (scr_grp_w == 3'd0) ? 14'd0 :
                            (scr_grp_w == 3'd1) ? 14'd2400 :
                            (scr_grp_w == 3'd2) ? 14'd4800 :
                            (scr_grp_w == 3'd3) ? 14'd7200 : 14'd9600;
    wire [13:0] play_addr0 = scr_base0 + ({9'd0, cr0} << 6) + ({9'd0, cr0} << 4) + {7'd0, cc0};

    // Info card (state 19): "new at this grade" text, ROM 12288 + (grade-1)*1024 + row*64 + col
    // Stuck box (state 23): "no moves" text, ROM 12000 + row*64 + col   (both written by gen_assets.py)
    // info card: new grade (state 19, D..A) or the rules card of the current grade (state 25, F..A)
    wire is_info0     = ((scr_e == 5'd19) && (grade != 3'd0)) || (scr_e == 5'd25);
    wire is_stuck0    = (scr_e == 5'd23);
    wire in_info_card0 = is_info0 && (x >= 10'd90 && x <= 10'd549 && ye >= 10'd58 && ye <= 10'd421);
    wire in_info_txt0  = is_info0 && (cr0 >= 5'd7 && cr0 <= 5'd22 && cc0 >= 7'd14 && cc0 <= 7'd65);
    wire in_stuck_box0 = is_stuck0 && (x >= 10'd180 && x <= 10'd459 && ye >= 10'd128 && ye <= 10'd239);
    wire in_stuck_txt0 = is_stuck0 && (cr0 >= 5'd9 && cr0 <= 5'd13 && cc0 >= 7'd24 && cc0 <= 7'd55);
    wire [4:0]  info_r0 = cr0 - 5'd7;
    wire [6:0]  info_c0 = cc0 - 7'd14;
    wire [2:0]  info_g0 = grade;
    wire [4:0]  stuck_r0 = cr0 - 5'd9;
    wire [6:0]  stuck_c0 = cc0 - 7'd24;
    wire [14:0] text_addr0 = in_info_txt0  ? {2'b10, info_g0, info_r0[3:0], info_c0[5:0]} :   // 16384 + grade*1024 + row*64 + col
                             in_info_card0 ? 15'd16447 :                       // a space (col 63 is never used)
                             in_stuck_txt0 ? (14'd12000 + {5'd0, stuck_r0[2:0], 6'd0} + {8'd0, stuck_c0[5:0]}) :
                             play_addr0;
    wire no_spr0 = in_info_card0 || in_stuck_box0;

    // Sprite address mux (Stage 0)
    wire is_cut0 = (scr_e == 5'd18) && (cut_mode != 2'd0);
    wire in_cut_card0 = is_cut0 && (x >= 10'd128 && x <= 10'd511 && ye >= 10'd74 && ye <= 10'd395);

    // grade A: the board shakes 2 px left / right during the 3 s rotation warning
    wire rot_shk0 = (grade == 3'd4) && (rot_time <= 6'd3) && (rot_time != 6'd0) && (scr_e == 5'd1);
    wire [9:0] xb = !rot_shk0 ? x : anim_cnt[2] ? (x - 10'd2) : (x + 10'd2);
    wire in_board0 = (xb >= 10'd192 && xb < 10'd448 && ye >= 10'd64 && ye < 10'd320);
    wire [2:0] bcol0 = xb[9:5] - 3'd6;
    wire [2:0] brow0 = ye[9:5] - 3'd2;
    wire [5:0] cell_id0 = {brow0, bcol0};
    wire [4:0] cx0 = xb[4:0];
    wire [4:0] cy0 = ye[4:0];
    wire in_pop0   = (scr_e == 5'd17) && (x >= 10'd204 && x <= 10'd438 && ye >= 10'd166 && ye <= 10'd212);
    // "POP QUIZ" alarm clock: shakes left/right when it has 2 moves or less
    wire bb_ring0  = bomb_active && (bomb_count <= 4'd2);
    wire [4:0] bb_org0 = !bb_ring0 ? 5'd4 : anim_cnt[1] ? 5'd6 : 5'd2;
    wire in_bbomb0 = (scr_grp_w == 3'd0) && !in_cut_card0 && !no_spr0 && !in_pop0 && in_board0 && bomb_active && (cell_id0 == bomb_pos) &&
                     (cx0 >= bb_org0 && cx0 < bb_org0 + 5'd24 && cy0 >= 5'd4 && cy0 < 5'd28);

    wire in_trophy_top0 = (scr_grp_w == 3'd0) && (x >= 10'd16 && x < 10'd40 && ye >= 10'd14 && ye < 10'd38);
    wire in_prof_top0   = (scr_grp_w == 3'd0) && (x >= 10'd546 && x < 10'd570 && ye >= 10'd14 && ye < 10'd38);
    wire in_leg_bomb0   = (scr_grp_w == 3'd0) && !in_cut_card0 && !no_spr0 && (x >= 10'd472 && x < 10'd496 && ye >= 10'd128 && ye < 10'd152);
    wire [9:0] qb_xl0 = anim_cnt[1] ? 10'd121 : 10'd119;
    wire [9:0] qb_xr0 = anim_cnt[1] ? 10'd495 : 10'd497;
    wire in_blast_quiz0 = (scr_grp_w == 3'd2) && (ye >= 10'd94 && ye < 10'd118) &&
                          ((x >= qb_xl0 && x < qb_xl0 + 10'd24) || (x >= qb_xr0 && x < qb_xr0 + 10'd24));
    wire in_prof_win0   = (scr_grp_w == 3'd4) && (x >= 10'd132 && x < 10'd196 && ye >= 10'd196 && ye < 10'd260);
    // WIN: the goose graduates (cap, gown, diploma) in place of the trophy; GAME OVER: jobless goose on the desk
    //   both drawn 3x (96x96); x / 3 = (x * 43) >> 7, exact for 0..95
    wire in_grad_win0   = (scr_grp_w == 3'd4) && (x >= 10'd424 && x < 10'd520 && ye >= 10'd166 && ye < 10'd262);
    wire in_jobless0    = (scr_grp_w == 3'd3) && (x >= 10'd64 && x < 10'd160 && ye >= 10'd350 && ye < 10'd446);

    // Idle corner mascots on PLAY (bottom-left Goose 64x64, bottom-right PPeem 64x64)
    //   Goose hops for joy during a line clear; PPeem shakes when the bomb or the move timer is about to run out
    wire [3:0] goose_hop0 = (scr_e != 5'd17) ? 4'd0 : fx_phase[4] ? (4'd15 - fx_phase[3:0]) : fx_phase[3:0];
    wire ppeem_shake0 = (bomb_active && bomb_count <= 4'd2) || ((grade >= 3'd1) && (move_time <= 6'd5));
    wire [9:0] y_cg0 = 10'd380 + (anim_cnt[5] ? 10'd2 : 10'd0) - {6'd0, goose_hop0};
    wire [9:0] y_cp0 = 10'd380 + (anim_cnt[5] ? 10'd0 : 10'd2);
    wire [9:0] x_cp0 = !ppeem_shake0 ? 10'd532 : anim_cnt[1] ? 10'd534 : 10'd530;
    wire in_corner_goose0 = (scr_grp_w == 3'd0) && !(is_cut0 && cut_mode == 2'd1) && !no_spr0 &&
                            (x >= 10'd40 && x < 10'd104 && ye >= y_cg0 && ye < y_cg0 + 10'd64);
    wire in_corner_ppeem0 = (scr_grp_w == 3'd0) && !(is_cut0 && cut_mode == 2'd2) && !no_spr0 &&
                            (x >= x_cp0 && x < x_cp0 + 10'd64 && ye >= y_cp0 && ye < y_cp0 + 10'd64);

    // Center Cutscene hero & weapon sprites
    wire [2:0] cut_slide0 = (fx_phase < 5'd8) ? fx_phase[2:0] : 3'd7;
    wire [2:0] cut_inv0   = 3'd7 - cut_slide0;
    wire [9:0] cgoose_x0  = 10'd256 - ({7'd0, cut_inv0} * 10'd28);
    wire [9:0] cgoose_y0  = 10'd126 + (fx_phase[1] ? 10'd0 : 10'd3);
    wire in_cut_goose0    = is_cut0 && (cut_mode == 2'd1) &&
                            (x >= cgoose_x0 && x < cgoose_x0 + 10'd128 && ye >= cgoose_y0 && ye < cgoose_y0 + 10'd128);

    wire [9:0] cppeem_x0  = 10'd276 + ({7'd0, cut_inv0} * 10'd32);
    wire [9:0] cppeem_y0  = 10'd128;
    wire in_cut_ppeem0    = is_cut0 && (cut_mode == 2'd2) &&
                            (x >= cppeem_x0 && x < cppeem_x0 + 10'd128 && ye >= cppeem_y0 && ye < cppeem_y0 + 10'd128);

    wire club_swing0      = (fx_phase >= 5'd12 && fx_phase < 5'd16);
    wire club_smash0      = (fx_phase >= 5'd16);
    wire [9:0] cclub_x0   = club_smash0 ? 10'd192 :
                            club_swing0 ? 10'd206 : (cppeem_x0 - 10'd46);
    wire [9:0] cclub_y0   = club_smash0 ? (10'd214 + (fx_phase[0] ? 10'd0 : 10'd2)) :
                            club_swing0 ? 10'd172 : 10'd126;
    wire in_cut_club0     = is_cut0 && (cut_mode == 2'd2) &&
                            (x >= cclub_x0 && x < cclub_x0 + 10'd64 && ye >= cclub_y0 && ye < cclub_y0 + 10'd64);

    reg [13:0] spr_addr0;
    reg spr_active0;
    wire [9:0] sx_tt = x - 10'd16,  sy_tt = ye - 10'd14;
    wire [9:0] sx_pt = x - 10'd546, sy_pt = ye - 10'd14;
    wire [9:0] sx_lb = x - 10'd472, sy_lb = ye - 10'd128;
    wire [9:0] sx_bq = (x < 10'd320) ? (x - qb_xl0) : (x - qb_xr0), sy_bq = ye - 10'd94;
    wire [9:0] sx_pw = (x - 10'd132) >> 1, sy_pw = (ye - 10'd196) >> 1;
    wire [9:0] dx_g3 = in_grad_win0 ? (x - 10'd424) : (x - 10'd64);     // grad / jobless share one /3
    wire [9:0] dy_g3 = in_grad_win0 ? (ye - 10'd166) : (ye - 10'd350);
    wire [12:0] mx_g3 = {6'd0, dx_g3[6:0]} * 13'd43;
    wire [12:0] my_g3 = {6'd0, dy_g3[6:0]} * 13'd43;
    wire [4:0] sx_g3 = mx_g3[11:7], sy_g3 = my_g3[11:7];
    wire [4:0] bx_bb = cx0 - bb_org0, by_bb = cy0 - 5'd4;
    wire [9:0] sx_cg = x - 10'd40,  sy_cg = ye - y_cg0;
    wire [9:0] sx_cp = x - x_cp0,   sy_cp = ye - y_cp0;
    wire [9:0] sx_mg = x - cgoose_x0, sy_mg = ye - cgoose_y0;
    wire [9:0] sx_mp = x - cppeem_x0, sy_mp = ye - cppeem_y0;
    wire [9:0] sx_mc = x - cclub_x0,  sy_mc = ye - cclub_y0;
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
            spr_addr0 = 14'h0640 + (sy_bq[4:0] * 14'd24) + {9'd0, sx_bq[4:0]};   // alarm clock
        end else if (in_prof_win0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h0000 + ({9'd0, sy_pw[4:0]} << 5) + {9'd0, sx_pw[4:0]};
        end else if (in_grad_win0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h1800 + {4'd0, sy_g3, sx_g3};
        end else if (in_jobless0) begin
            spr_active0 = 1'b1;
            spr_addr0 = 14'h1C00 + {4'd0, sy_g3, sx_g3};
        end
    end

    // Stage 1 Registers
    reg [9:0] x1, y1, yr1;        // y1 = y on the drawn page (shifted during a page slide), yr1 = real y
    reg tr_band1, tr_edge1;
    reg hs1, vs1, von1;
    reg [2:0] scr1;
    reg [7:0] static_ch1;
    reg [4:0] spr_idx1;
    reg spr_active1;
    // helper button strip in the REPORT CARD: geometry worked out one pixel early (see hb_zone)
    wire [9:0] hb_x0 = x - 10'd2;
    wire [9:0] hb_y0 = ye - 10'd5;
    reg        hbz_g1, hbl_g1, hb_hi1, hb_cut1, hb_right1;
    reg [6:0]  hb_cc;
    reg [2:0]  hb_px;
    reg [3:0]  hb_py;
    always @(posedge clk) begin
        hbz_g1    <= (x >= 10'd16) && (x <= 10'd172) && (ye >= 10'd288) && (ye <= 10'd312);
        hbl_g1    <= (x >= 10'd16) && (x <= 10'd172) && (ye >= 10'd293) && (ye <= 10'd308);
        hb_hi1    <= (x >= 10'd90);    // under the rules card (x >= 90)
        hb_cut1   <= (x >= 10'd118);   // under the cutscene card mask (x >= 118)
        hb_right1 <= (x >= 10'd94);    // HAMR button side
        hb_cc     <= hb_x0[9:3];
        hb_px     <= hb_x0[2:0];
        hb_py     <= hb_y0[3:0];
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x1 <= 10'd0; y1 <= 10'd0; yr1 <= 10'd0;
            tr_band1 <= 1'b0; tr_edge1 <= 1'b0;
            hs1 <= 1'b1; vs1 <= 1'b1; von1 <= 1'b0;
            scr1 <= 3'd1;
            static_ch1 <= 8'h20;
            spr_idx1 <= 5'd0;
            spr_active1 <= 1'b0;
        end else begin
            x1 <= x; y1 <= ye; yr1 <= y;
            tr_band1 <= tr_band0; tr_edge1 <= tr_edge0;
            hs1 <= hs_in; vs1 <= vs_in; von1 <= video_on;
            scr1 <= scr_grp_w;
            static_ch1 <= ui_text_rom[text_addr0];
            spr_idx1 <= sprite_rom[spr_addr0];
            spr_active1 <= spr_active0;
        end
    end

    // -----------------------------------------------------------------------
    // Helper Functions (zero-multiplier chamfer rounded boxes)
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

    // -----------------------------------------------------------------------
    // Exam-paper theme palette ("exam booklet / report card")
    //   papers on a wooden desk, blue-black ink text, red pen marks,
    //   blocks are sticky notes, the board is graph paper
    // -----------------------------------------------------------------------
    localparam [11:0] C_SHEET   = 12'hfff;  // paper sheet
    localparam [11:0] C_CELL    = 12'hfff;  // graph-paper cell
    localparam [11:0] C_EDGE    = 12'hccd;  // paper edge
    localparam [11:0] C_RULE    = 12'hcdf;  // ruled notebook line
    localparam [11:0] C_GRID    = 12'hbcd;  // graph-paper grid line
    localparam [11:0] C_INK     = 12'h236;  // ballpoint ink
    localparam [11:0] C_INK_D   = 12'h124;  // dark ink (headlines)
    localparam [11:0] C_RED     = 12'hd23;  // red pen
    localparam [11:0] C_RED_T   = 12'hc12;  // red pen text
    localparam [11:0] C_RED_L   = 12'hfdd;  // pale red
    localparam [11:0] C_GREEN   = 12'h3a4;  // green pen
    localparam [11:0] C_GREEN_T = 12'h172;  // green pen text
    localparam [11:0] C_GREEN_L = 12'hcec;  // pale green
    localparam [11:0] C_PENCIL  = 12'h99a;  // pencil grey
    localparam [11:0] C_HL      = 12'hfe5;  // yellow highlighter
    localparam [11:0] C_HL2     = 12'hff9;  // light highlighter
    localparam [11:0] C_ICE     = 12'h5ad;  // ice frame
    localparam [11:0] C_FROST   = 12'hcef;  // ice frost dither
    localparam [11:0] C_SHADOW  = 12'h678;  // paper shadow on the desk
    localparam [11:0] C_ORANGE  = 12'hf93;

    // Sticky-note block colors (index 1..7)
    function [11:0] nt_base; input [2:0] c;
        begin
            case (c)
                3'd1: nt_base = 12'h8d5; // lime
                3'd2: nt_base = 12'hf67; // coral
                3'd3: nt_base = 12'h5ce; // cyan
                3'd4: nt_base = 12'hf93; // orange
                3'd5: nt_base = 12'hb7e; // purple
                3'd6: nt_base = 12'h68f; // blue
                3'd7: nt_base = 12'hfd4; // yellow
                default: nt_base = 12'hddd;
            endcase
        end
    endfunction

    function [11:0] nt_light; input [2:0] c;
        begin
            case (c)
                3'd1: nt_light = 12'hcf9;
                3'd2: nt_light = 12'hfab;
                3'd3: nt_light = 12'haef;
                3'd4: nt_light = 12'hfc8;
                3'd5: nt_light = 12'hdbf;
                3'd6: nt_light = 12'hacf;
                3'd7: nt_light = 12'hffa;
                default: nt_light = 12'heee;
            endcase
        end
    endfunction

    function [11:0] nt_dark; input [2:0] c;
        begin
            case (c)
                3'd1: nt_dark = 12'h4a2;
                3'd2: nt_dark = 12'hc34;
                3'd3: nt_dark = 12'h29a;
                3'd4: nt_dark = 12'hc60;
                3'd5: nt_dark = 12'h74a;
                3'd6: nt_dark = 12'h34b;
                3'd7: nt_dark = 12'hb90;
                default: nt_dark = 12'h999;
            endcase
        end
    endfunction

    // Sticky-note tile (16, 20 or 32 px): flat note, thin outline, folded bottom-right corner
    function [11:0] note_tile;
        input [2:0] c;
        input [4:0] lx, ly;
        input [5:0] sz;
        reg [5:0] lx6, ly6, invx, invy, f;
        reg [6:0] dsum;
        begin
            lx6 = {1'b0, lx};
            ly6 = {1'b0, ly};
            invx = (sz - 6'd1) - lx6;
            invy = (sz - 6'd1) - ly6;
            f = sz[5] ? 6'd8 : 6'd4;
            dsum = {1'b0, invx} + {1'b0, invy};
            if (dsum < {1'b0, f})
                note_tile = C_CELL;                                   // corner folded away
            else if (dsum == {1'b0, f})
                note_tile = nt_dark(c);                               // fold crease
            else if (invx <= f && invy <= f)
                note_tile = (invx == f || invy == f) ? nt_dark(c) : nt_light(c); // folded flap
            else if (lx6 == 6'd0 || ly6 == 6'd0 || lx6 == (sz - 6'd1) || ly6 == (sz - 6'd1))
                note_tile = nt_dark(c);
            else if (ly6 == 6'd1)
                note_tile = nt_light(c);                              // top sheen
            else
                note_tile = nt_base(c);
        end
    endfunction

    // Rounded distance (octagon approximation) for red-pen circles and punch holes
    function [9:0] oct_d;
        input [9:0] px, py, cx, cy;
        reg [9:0] dx, dy, mx, mn;
        begin
            dx = (px > cx) ? (px - cx) : (cx - px);
            dy = (py > cy) ? (py - cy) : (cy - py);
            mx = (dx > dy) ? dx : dy;
            mn = (dx > dy) ? dy : dx;
            oct_d = mx + (mn >> 2) + (mn >> 3);
        end
    endfunction

    function [3:0] pop8; input [7:0] v;
        begin
            pop8 = {3'd0, v[0]} + {3'd0, v[1]} + {3'd0, v[2]} + {3'd0, v[3]} +
                   {3'd0, v[4]} + {3'd0, v[5]} + {3'd0, v[6]} + {3'd0, v[7]};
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

    // Best score since power-on (lost on CPU reset / power off): latched when GAME OVER or WIN appears
    reg [13:0] best_sc;
    reg        new_rec, end_seen;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            best_sc <= 14'd0; new_rec <= 1'b0; end_seen <= 1'b0;
        end else begin
            end_seen <= (screen == 5'd14) || (screen == 5'd15);
            if (((screen == 5'd14) || (screen == 5'd15)) && !end_seen) begin
                new_rec <= (score > best_sc);
                if (score > best_sc) best_sc <= score;
            end
        end
    end
    wire [3:0] bsth, bshu, bste, bson;
    // frames since GAME OVER appeared (drives the grading animation further down)
    reg [7:0] over_t;                                          // frames since GAME OVER appeared
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) over_t <= 8'd0;
        else if (screen != 5'd14) over_t <= 8'd0;
        else if (frame_tk && over_t != 8'hff && tr_mode == 2'd0) over_t <= over_t + 8'd1;   // starts once the sheet has slid in
    end
    bin2bcd u_best (.bin(best_sc), .th(bsth), .hu(bshu), .te(bste), .on(bson));

    wire [13:0] cut_show_sc = (fx_phase >= 5'd16) ? cut_new_score : cut_old_score;
    wire [3:0] cth, chu, cte, con;
    bin2bcd u_cutsc (.bin(cut_show_sc), .th(cth), .hu(chu), .te(cte), .on(con));
    wire [13:0] cut_delta_sc = (cut_mode == 2'd1) ? (cut_new_score - cut_old_score) :
                               (cut_old_score >= cut_new_score) ? (cut_old_score - cut_new_score) : 14'd0;
    wire [3:0] dth, dhu, dte, don;
    bin2bcd u_cutdlt (.bin(cut_delta_sc), .th(dth), .hu(dhu), .te(dte), .on(don));

    // Line-clear score slip ("+40 GREAT!") shown over the board during the clear animation (state 17)
    wire [7:0] fx_row_full, fx_col_full;
    genvar gi;
    generate
        for (gi = 0; gi < 8; gi = gi + 1) begin : g_fxline
            assign fx_row_full[gi] = &fx_clear_mask[gi*8 +: 8];
            assign fx_col_full[gi] = fx_clear_mask[gi]    & fx_clear_mask[8+gi]  & fx_clear_mask[16+gi] & fx_clear_mask[24+gi] &
                                     fx_clear_mask[32+gi] & fx_clear_mask[40+gi] & fx_clear_mask[48+gi] & fx_clear_mask[56+gi];
        end
    endgenerate
    wire [4:0] fx_lines = {1'b0, pop8(fx_row_full)} + {1'b0, pop8(fx_col_full)};
    reg  [13:0] score_base;                       // score before the clear points were added
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) score_base <= 14'd0;
        else if (screen != 5'd17) score_base <= score;
    end
    wire show_pop = (scr_e == 5'd17);
    wire [13:0] pop_delta = (score >= score_base) ? (score - score_base) : 14'd0;
    wire [13:0] pop_show  = (pop_delta > 14'd999) ? 14'd999 : pop_delta;
    wire [3:0] pph, ppt, ppo;
    bin2bcd u_pop (.bin(pop_show), .th(), .hu(pph), .te(ppt), .on(ppo));
    wire [1:0] pop_nd = (pop_show >= 14'd100) ? 2'd3 : (pop_show >= 14'd10) ? 2'd2 : 2'd1;
    localparam [8*8-1:0] W_GOOD  = "GOOD!   ";
    localparam [8*8-1:0] W_GREAT = "GREAT!  ";
    localparam [8*8-1:0] W_SUPER = "SUPER!  ";
    localparam [8*8-1:0] W_PERF  = "PERFECT!";
    localparam [8*8-1:0] W_GRADED = " GRADED ";
    localparam [8*8-1:0] W_NEW    = "  NEW   ";
    localparam [8*8-1:0] W_RECORD = "RECORD! ";
    localparam [8*8-1:0] W_BEST   = "BEST    ";
    localparam [8*20-1:0] STR_NEWREC = "  * NEW RECORD! *   ";
    wire [8*8-1:0] pop_word = (fx_lines >= 5'd4) ? W_PERF : (fx_lines == 5'd3) ? W_SUPER :
                              (fx_lines == 5'd2) ? W_GREAT : W_GOOD;
    function [7:0] str8; input [8*8-1:0] str; input [2:0] i;
        begin str8 = str[8*(7 - i) +: 8]; end
    endfunction

    wire [6:0] cc1 = x1[9:3];
    wire [4:0] cr1 = y1[8:4];
    wire [2:0] px1 = x1[2:0];
    wire [3:0] py1 = y1[3:0];

    wire is_cut1 = (scr_e == 5'd18) && (cut_mode != 2'd0);
    wire in_cut_card1 = is_cut1 && (x1 >= 10'd128 && x1 <= 10'd511 && y1 >= 10'd74 && y1 <= 10'd395);
    wire in_cut_mask1 = is_cut1 && (x1 >= 10'd118 && x1 <= 10'd519 && y1 >= 10'd70 && y1 <= 10'd403);

    wire has_ice = (|ice);
    wire is_info1      = ((scr_e == 5'd19) && (grade != 3'd0)) || (scr_e == 5'd25);
    wire is_rules1     = (scr_e == 5'd25);
    wire is_stuck1     = (scr_e == 5'd23);
    wire is_hammer1    = (scr_e == 5'd21);
    wire in_info_card1 = is_info1 && (x1 >= 10'd90 && x1 <= 10'd549 && y1 >= 10'd58 && y1 <= 10'd421);
    wire in_stuck_box1 = is_stuck1 && (x1 >= 10'd180 && x1 <= 10'd459 && y1 >= 10'd128 && y1 <= 10'd239);
    wire in_stuck_txt1 = is_stuck1 && (cr1 >= 5'd9 && cr1 <= 5'd13 && cc1 >= 7'd24 && cc1 <= 7'd55);
    // helper buttons in the STATUS panel (hit boxes in game_ctrl.v): 5 px of paper above and below,
    // same margin left and right of the pair
    wire in_hbtn_s = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd24, 10'd289, 10'd91, 10'd312, 4'd4);
    wire in_hbtn_h = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd96, 10'd289, 10'd163, 10'd312, 4'd4);
    wire hbtn_s_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd24, 10'd289, 10'd91, 10'd312, 4'd4, 3'd2);
    wire hbtn_h_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd96, 10'd289, 10'd163, 10'd312, 4'd4, 3'd2);
    // their labels sit off the 8x16 text grid (2 px right, 5 px down) so each one is centred in its button
    wire hb_ok   = (scr1 == 3'd0) && !(is_info1 && hb_hi1) && !(is_cut1 && hb_cut1);
    wire hb_zone = hb_ok && hbz_g1;    // the button strip (y 288..312): only the labels are drawn as text here
    wire hb_lbl  = hb_ok && hbl_g1;    // the shifted text cell of the labels (y 293..308)

    // short fixed strings (index 0 = first character)
    localparam [8*20-1:0] STR_HAMMER = "HAMMER: PICK CELL   ";
    localparam [8*20-1:0] STR_STUCK  = "STUCK! USE HELPER   ";
    localparam [8*20-1:0] STR_AUTO   = "AUTO PLAY (SW7)     ";
    localparam [8*20-1:0] STR_INFO   = "GRADE ?  NEW RULES! ";
    localparam [8*20-1:0] STR_RULES  = "GRADE ?  THE RULES  ";
    function [7:0] str20; input [8*20-1:0] str; input [4:0] i;
        begin str20 = str[8*(19 - i) +: 8]; end
    endfunction
    // teacher's comment on the GAME OVER report card, by final grade (centred on cc 30..49)
    localparam [8*20-1:0] NOTE_F = "SEE ME AFTER CLASS! ";
    localparam [8*20-1:0] NOTE_D = "NEEDS MORE PRACTICE ";
    localparam [8*20-1:0] NOTE_C = "    GOOD EFFORT!    ";
    localparam [8*20-1:0] NOTE_B = "     WELL DONE!     ";
    localparam [8*20-1:0] NOTE_A = "   ALMOST THERE!    ";
    wire [8*20-1:0] over_note = (final_grade == 3'd1) ? NOTE_D : (final_grade == 3'd2) ? NOTE_C :
                                (final_grade == 3'd3) ? NOTE_B : (final_grade == 3'd4) ? NOTE_A : NOTE_F;
    wire rot_warn = (scr1 == 3'd0) && (grade == 3'd4) && (rot_time <= 6'd3) && (rot_time != 6'd0);
    // big "ROTATE IN n!" banner over the board while playing (same place as the line-clear slip)
    wire rot_banner = rot_warn && (scr_e == 5'd1);
    localparam [8*12-1:0] STR_ROTIN = "ROTATE IN 0!";

    function [7:0] ahex; input [3:0] d;
        begin ahex = (d < 4'd10) ? {4'h3, d} : (8'h41 + {4'd0, d - 4'd10}); end
    endfunction

    function [7:0] hid_ch;
        input [1:0] mode;
        input [3:0] idx; // 0..8 -> "MOUSE OK!" / "USE MOUSE" / "Ws:XX CDn"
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
            end else if (mode == 2'd1) begin
                case (idx) // "MOUSE OK!"
                    4'd0: hid_ch = 8'h4D; // M
                    4'd1: hid_ch = 8'h4F; // O
                    4'd2: hid_ch = 8'h55; // U
                    4'd3: hid_ch = 8'h53; // S
                    4'd4: hid_ch = 8'h45; // E
                    4'd5: hid_ch = 8'h20;
                    4'd6: hid_ch = 8'h4F; // O
                    4'd7: hid_ch = 8'h4B; // K
                    4'd8: hid_ch = 8'h21; // !
                    default: hid_ch = 8'h20;
                endcase
            end else begin
                case (idx) // keyboard plugged in: "USE MOUSE" (the game is mouse only)
                    4'd0: hid_ch = 8'h55; // U
                    4'd1: hid_ch = 8'h53; // S
                    4'd2: hid_ch = 8'h45; // E
                    4'd3: hid_ch = 8'h20;
                    4'd4: hid_ch = 8'h4D; // M
                    4'd5: hid_ch = 8'h4F; // O
                    4'd6: hid_ch = 8'h55; // U
                    4'd7: hid_ch = 8'h53; // S
                    4'd8: hid_ch = 8'h45; // E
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
                if (best_sc != 14'd0) begin
                    if (cr1 == 5'd4 && cc1 >= 7'd58 && cc1 <= 7'd62) dyn_ch = str8(W_BEST, cc1[2:0] - 3'd2);
                    if (cr1 == 5'd5) begin
                        if (cc1 == 7'd62) dyn_ch = adig(bsth);
                        if (cc1 == 7'd63) dyn_ch = adig(bshu);
                        if (cc1 == 7'd64) dyn_ch = adig(bste);
                        if (cc1 == 7'd65) dyn_ch = adig(bson);
                    end
                end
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
                if (cr1 == 5'd17 && cc1 >= 7'd30 && cc1 <= 7'd49) dyn_ch = str20(over_note, cc1 - 7'd30);
                if (cr1 == 5'd14 && cc1 >= 7'd51 && cc1 <= 7'd58)
                    dyn_ch = (over_t < 8'd78) ? 8'h20 : str8(new_rec ? W_NEW : W_GRADED, cc1[2:0] - 3'd3);
                if (cr1 == 5'd15 && cc1 >= 7'd51 && cc1 <= 7'd58 && new_rec)
                    dyn_ch = (over_t < 8'd78) ? 8'h20 : str8(W_RECORD, cc1[2:0] - 3'd3);
                if (cr1 == 5'd15) begin
                    if (cc1 == 7'd44) dyn_ch = adig(sth);
                    if (cc1 == 7'd45) dyn_ch = adig(shu);
                    if (cc1 == 7'd46) dyn_ch = adig(ste);
                    if (cc1 == 7'd47) dyn_ch = adig(son);
                end
            end
            3'd4: begin // WIN
                if (cr1 == 5'd19 && cc1 >= 7'd30 && cc1 <= 7'd49 && new_rec) dyn_ch = str20(STR_NEWREC, cc1 - 7'd30);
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
    // "PASSED" stamp on the REPORT CARD during a promotion (cutscene + rules card)
    wire stamp_on  = (scr_e == 5'd19 && grade != 3'd0) || (scr_e == 5'd18 && cut_mode == 2'd1);
    wire stamp_txt = stamp_on && (scr1 == 3'd0) && (cr1 == 5'd6) && (cc1 >= 7'd3) && (cc1 <= 7'd10);
    wire [6:0] stamp_i = cc1 - 7'd3;
    localparam [8*8-1:0] W_PASSED = " PASSED ";
    reg [7:0] txt_ch;
    always @(*) begin
        txt_ch = dyn_ch;
        if (scr1 == 3'd0) begin
            if (hb_zone) begin
                txt_ch = 8'h20;
                if (hb_lbl) case (hb_cc)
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
            if (stamp_txt) txt_ch = str8(W_PASSED, stamp_i[2:0]);
            if (in_info_card1) txt_ch = static_ch1;
            if (in_stuck_txt1) txt_ch = static_ch1;
        end
    end

    wire [7:0] fbits;
    font_rom u_font(.ch(txt_ch), .row(hb_zone ? hb_py : py1), .bits(fbits));
    wire text_pix = fbits[3'd7 - (hb_zone ? hb_px : px1)];

    // -----------------------------------------------------------------------
    // Headline 2x Text (SCORE / ROAD TO A / LOGIC QUIZ / GAME OVER / YOU GOT AN A / score slip)
    // -----------------------------------------------------------------------
    wire [9:0] yb = (y1 >= 10'd12) ? (y1 - 10'd12) : 10'd0;
    wire br_ok = (y1 >= 10'd12) && (yb[9:5] < 5'd15);
    wire [3:0] br1 = yb[8:5];
    wire [5:0] bc1 = x1[9:4];
    wire [3:0] hrow = yb[4:1];
    wire [2:0] hcol = x1[3:1];

    wire [5:0] pop_i = bc1 - 6'd19;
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
                    hch = (bc1 == 6'd17) ? gletter(grade) : str20(is_rules1 ? STR_RULES : STR_INFO, bc1 - 6'd11);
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
                end else if (rot_banner && br1 == 4'd5 && bc1 >= 6'd14 && bc1 <= 6'd25) begin
                    // grade A: "ROTATE IN 3!" countdown over the board
                    hch = (bc1 == 6'd24) ? adig(ron) : STR_ROTIN[8*(11 - (bc1 - 6'd14)) +: 8];
                end else if (show_pop && br1 == 4'd5 && bc1 >= 6'd14 && bc1 <= 6'd26) begin
                    // line-clear score slip: "+NNN WORD" (number right-aligned at bc 17, word from bc 19)
                    case (bc1)
                        6'd14: hch = (pop_nd == 2'd3) ? 8'h2B : 8'h20;
                        6'd15: hch = (pop_nd == 2'd3) ? adig(pph) : (pop_nd == 2'd2) ? 8'h2B : 8'h20;
                        6'd16: hch = (pop_nd != 2'd1) ? adig(ppt) : 8'h2B;
                        6'd17: hch = adig(ppo);
                        6'd18: hch = 8'h20;
                        default: hch = str8(pop_word, pop_i[2:0]);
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
                    6'd14: hch = 8'h59; 6'd15: hch = 8'h4F; 6'd16: hch = 8'h55;
                    6'd18: hch = 8'h47; 6'd19: hch = 8'h4F; 6'd20: hch = 8'h54;
                    6'd22: hch = 8'h41; 6'd23: hch = 8'h4E;
                    6'd25: hch = 8'h41;
                endcase
            end
        endcase
    end

    wire [7:0] hbits;
    font_rom u_hfont(.ch(hch), .row(hrow), .bits(hbits));
    wire head_pix = br_ok && hbits[3'd7 - hcol];

    // Bomb cell countdown digit (inside 24x24 bomb sphere on board)
    wire [9:0] xb1 = !rot_banner ? x1 : anim_cnt[2] ? (x1 - 10'd2) : (x1 + 10'd2);
    wire inb1 = (xb1 >= 10'd192 && xb1 < 10'd448 && y1 >= 10'd64 && y1 < 10'd320);
    wire [2:0] bcol1 = xb1[9:5] - 3'd6;
    wire [2:0] brow1 = y1[9:5] - 3'd2;
    wire [5:0] cell_id1 = {brow1, bcol1};
    wire [4:0] cx1 = xb1[4:0];
    wire [4:0] cy1 = y1[4:0];
    wire bomb_cell1 = (scr1 == 3'd0) && inb1 && bomb_active && (cell_id1 == bomb_pos);
    wire [7:0] bdig_ch = {4'h3, bomb_count};
    wire [3:0] bdig_row = cy1 - 5'd11;
    wire [4:0] bd_org1  = !(bomb_count <= 4'd2) ? 5'd12 : anim_cnt[1] ? 5'd14 : 5'd10;
    wire [4:0] bd_dx1   = cx1 - bd_org1;
    wire [2:0] bdig_col = bd_dx1[2:0];
    wire [7:0] bdig_bits;
    font_rom u_bfont(.ch(bdig_ch), .row(bdig_row), .bits(bdig_bits));
    wire bomb_dig_pix = bomb_cell1 && (cx1 >= bd_org1 && cx1 < bd_org1 + 5'd8 && cy1 >= 5'd11 && cy1 < 5'd27) &&
                        bdig_bits[3'd7 - bdig_col];

    // -----------------------------------------------------------------------
    // Geometry & Layer Composition (Stage 1 -> Stage 2)
    // -----------------------------------------------------------------------
    // Modern study desk: flat blue-grey desk mat with a faint dot grid (darker on GAME OVER)
    wire desk_dim         = (scr1 == 3'd3);
    wire desk_dot         = (x1[3:1] == 3'b100) && (y1[3:1] == 3'b100);
    wire [11:0] desk_rgb  = desk_dim ? (desk_dot ? 12'h678 : 12'h567) : (desk_dot ? 12'h9bc : 12'h8ab);

    // ruled notebook line under every 16 px text row
    wire ruled1 = (y1[3:0] == 4'd15);

    // Exam header strip (PLAY + QUIZ)
    wire top_scr       = (scr1 == 3'd0) || (scr1 == 3'd2);
    wire in_top_sh     = top_scr && in_rbox(x1, y1, 10'd12, 10'd10, 10'd635, 10'd54, 4'd2);
    wire in_top_bar    = top_scr && in_rbox(x1, y1, 10'd8, 10'd6, 10'd631, 10'd50, 4'd2);
    wire top_border    = top_scr && in_rbox_edge(x1, y1, 10'd8, 10'd6, 10'd631, 10'd50, 4'd2, 3'd1);
    wire top_red_line  = (y1 == 10'd46 || y1 == 10'd48);
    wire score_blank   = (y1 == 10'd41) && (((scr1 == 3'd0) && x1 >= 10'd144 && x1 < 10'd208) ||
                                            ((scr1 == 3'd2) && x1 >= 10'd112 && x1 < 10'd176));

    // REPORT CARD (left), CHEAT SHEET (right), graph-paper board sheet
    wire in_stat_sh    = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd18, 10'd68, 10'd178, 10'd322, 4'd2);
    wire in_stat       = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd14, 10'd64, 10'd174, 10'd318, 4'd2);
    wire stat_border   = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd14, 10'd64, 10'd174, 10'd318, 4'd2, 3'd1);

    wire in_leg_sh     = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd468, 10'd68, 10'd628, 10'd322, 4'd2);
    wire in_leg        = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd464, 10'd64, 10'd624, 10'd318, 4'd2);
    wire leg_border    = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd464, 10'd64, 10'd624, 10'd318, 4'd2, 3'd1);

    wire in_board_sh   = (scr1 == 3'd0) && in_rbox(xb1, y1, 10'd188, 10'd60, 10'd457, 10'd329, 4'd2);
    wire in_board_frm  = (scr1 == 3'd0) && in_rbox(xb1, y1, 10'd184, 10'd56, 10'd453, 10'd325, 4'd2);
    wire board_frm_bd  = (scr1 == 3'd0) && in_rbox_edge(xb1, y1, 10'd184, 10'd56, 10'd453, 10'd325, 4'd2, 3'd2);

    // Journey bar boxes (F, D, C, B, A at cc=43,48,53,58,63 -> x0=334,374,414,454,494)
    wire [2:0] jbox_i = (x1 < 10'd370) ? 3'd0 : (x1 < 10'd410) ? 3'd1 :
                        (x1 < 10'd450) ? 3'd2 : (x1 < 10'd490) ? 3'd3 : 3'd4;
    wire [9:0] jx0 = 10'd334 + ({7'd0, jbox_i} * 10'd40);
    wire in_jbox = (scr1 == 3'd0) && (x1 >= 10'd334 && x1 < 10'd522) &&
                   in_rbox(x1, y1, jx0, 10'd11, jx0 + 10'd27, 10'd34, 4'd3);
    wire jbox_bd = (scr1 == 3'd0) && (x1 >= 10'd334 && x1 < 10'd522) &&
                   in_rbox_edge(x1, y1, jx0, 10'd11, jx0 + 10'd27, 10'd34, 4'd3, 3'd2);
    wire in_jlink = (scr1 == 3'd0) && (y1 == 10'd22) && x1[1] &&
                    ((x1 >= 10'd362 && x1 < 10'd374) || (x1 >= 10'd402 && x1 < 10'd414) ||
                     (x1 >= 10'd442 && x1 < 10'd454) || (x1 >= 10'd482 && x1 < 10'd494) ||
                     (x1 >= 10'd522 && x1 < 10'd544));

    // Move timer: pencil (see pencil_px below); it blinks red at <= 5 s
    wire move_hurry  = (grade >= 3'd1) && (move_time <= 6'd5);
    // SHUF / HAMR buttons blink orange as a reminder: board stuck, or the move timer is about to run out
    wire hb_blink    = (is_stuck1 || (move_hurry && scr_e == 5'd1)) && anim_cnt[3];

    // Cheat-sheet 20x20 icons drawn like the real board cells (ice, green / red ghost)
    wire in_leg_ice   = (scr1 == 3'd0) && (x1 >= 10'd474 && x1 < 10'd494 && y1 >= 10'd86  && y1 < 10'd106);
    wire in_leg_green = (scr1 == 3'd0) && (x1 >= 10'd474 && x1 < 10'd494 && y1 >= 10'd178 && y1 < 10'd198);
    wire in_leg_red   = (scr1 == 3'd0) && (x1 >= 10'd474 && x1 < 10'd494 && y1 >= 10'd226 && y1 < 10'd246);
    wire [4:0] lg_x   = x1[4:0] - 5'd26;                        // 474 -> 0
    wire [4:0] lg_y   = in_leg_ice ? (y1[4:0] - 5'd22) :        //  86 -> 0
                        in_leg_green ? (y1[4:0] - 5'd18) :      // 178 -> 0
                                       (y1[4:0] - 5'd2);        // 226 -> 0
    wire lg_edge      = (lg_x <= 5'd1) || (lg_x >= 5'd18) || (lg_y <= 5'd1) || (lg_y >= 5'd18);

    // ---------------- Sticky-note "slap": newly placed notes pop in and bounce ----------------
    reg [63:0] occ_last, slap_mask;
    reg [3:0]  slap_t;                                         // 12 .. 1 frames left
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            occ_last <= 64'd0; slap_mask <= 64'd0; slap_t <= 4'd0;
        end else if (frame_tk) begin
            occ_last <= occupied;
            if (|(occupied & ~occ_last)) begin
                slap_mask <= occupied & ~occ_last;
                slap_t    <= 4'd12;
            end else if (slap_t != 4'd0)
                slap_t <= slap_t - 4'd1;
        end
    end
    // inset per frame: 6,5,4,3,2,1 (grow), 0, 1, 1 (bounce), 0 ...
    wire [3:0] slap_tm6 = slap_t - 4'd6;
    wire [2:0] slap_in  = (slap_t >= 4'd7) ? slap_tm6[2:0] : (slap_t == 4'd5 || slap_t == 4'd4) ? 3'd1 : 3'd0;

    // Board cells & Clear/Prediction FX math
    wire [2:0] cidx1 = color[cell_id1 * 3 +: 3];
    wire occ_cell1   = occupied[cell_id1];
    wire ice_cell1   = ice[cell_id1];
    wire sel_none    = (sel_sw == 2'd3);
    wire sel_used    = sel_none ? 1'b1 : slot_used[sel_sw];
    wire ghost_show  = (scr_e == 5'd1) && !sel_none && !sel_used;
    wire ghost_cell1 = ghost_mask[cell_id1] && ghost_show;
    wire pred_cell1  = ghost_show && ghost_fits && pred_clear_mask[cell_id1];
    wire any_pred    = ghost_show && ghost_fits && (|pred_clear_mask);
    wire fx_cell1    = (scr_e == 5'd17) && fx_clear_mask[cell_id1];
    wire [4:0] dx_c  = (cx1 >= 5'd16) ? (cx1 - 5'd16) : (5'd15 - cx1);
    wire [4:0] dy_c  = (cy1 >= 5'd16) ? (cy1 - 5'd16) : (5'd15 - cy1);
    wire [4:0] rad_c = (dx_c > dy_c) ? dx_c : dy_c;
    wire [4:0] keep_r = 5'd15 - {1'b0, fx_phase[3:0]};
    // distance to the nearest cell edge (0 = outermost pixel)
    wire [4:0] ex1 = (cx1 < 5'd16) ? cx1 : (5'd31 - cx1);
    wire [4:0] ey1 = (cy1 < 5'd16) ? cy1 : (5'd31 - cy1);
    wire [4:0] edge_d1 = (ex1 < ey1) ? ex1 : ey1;
    // newly placed note: grows from the cell centre with a dark rim, then flashes once
    wire slap_cell1  = (slap_t != 4'd0) && slap_mask[cell_id1];
    wire [2:0] nt_in = slap_cell1 ? slap_in : 3'd0;
    wire nt_inside   = (edge_d1 >= {2'd0, nt_in});           // grows from the cell centre
    wire nt_rim      = (nt_in != 3'd0) && (edge_d1 == {2'd0, nt_in});
    wire [11:0] nt_px = nt_rim ? nt_dark(cidx1) : note_tile(cidx1, cx1, cy1, 6'd32);
    wire slap_flash  = slap_cell1 && (slap_t == 4'd6 || slap_t == 4'd5);
    // pencil dashes for the ghost outline
    wire [4:0] cx_d = cx1 + 5'd2;
    wire [4:0] cy_d = cy1 + 5'd2;
    wire ghost_dash = (ey1 <= ex1) ? !cx_d[2] : !cy_d[2];
    // highlighter colors cycling over the line that is about to clear
    wire [1:0] neon_sel = anim_cnt[4:3] + brow1[1:0] + bcol1[1:0];
    wire [11:0] pred_hl = (neon_sel == 2'd0) ? 12'hfd3 :
                          (neon_sel == 2'd1) ? 12'h9e6 :
                          (neon_sel == 2'd2) ? 12'hf9c : 12'hfb5;
    // red-pen strike through each cleared line
    wire fx_strike = (fx_row_full[brow1] && (cy1 == 5'd15 || cy1 == 5'd16)) ||
                     (fx_col_full[bcol1] && (cx1 == 5'd15 || cx1 == 5'd16));
    wire cursor_cell1 = (scr_e == 5'd1) && (cell_id1 == {cursor_row, cursor_col});
    wire cursor_bracket = cursor_cell1 &&
                          ((cx1 < 5'd8 || cx1 > 5'd23) && (cy1 < 5'd3 || cy1 > 5'd28) ||
                           (cy1 < 5'd8 || cy1 > 5'd23) && (cx1 < 5'd3 || cx1 > 5'd28));

    // Line-clear score slip over the board ("+40 GREAT!")
    wire in_pop_sh  = show_pop && in_rbox(x1, y1, 10'd207, 10'd169, 10'd438, 10'd212, 4'd2);
    wire in_pop_box = show_pop && in_rbox(x1, y1, 10'd204, 10'd166, 10'd435, 10'd209, 4'd2);
    wire pop_bd     = show_pop && in_rbox_edge(x1, y1, 10'd204, 10'd166, 10'd435, 10'd209, 4'd2, 3'd2);
    wire in_rot_box = rot_banner && in_rbox(x1, y1, 10'd204, 10'd166, 10'd435, 10'd209, 4'd2);
    wire rot_bd     = rot_banner && in_rbox_edge(x1, y1, 10'd204, 10'd166, 10'd435, 10'd209, 4'd2, 3'd3);

    // Tray: manila folder with 3 index cards (x=160, 272, 384; y=346..441)
    wire in_tray_sh   = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd148, 10'd340, 10'd499, 10'd470, 4'd3);
    wire in_tray_dock = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd144, 10'd336, 10'd495, 10'd466, 4'd3);
    wire tray_dock_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd144, 10'd336, 10'd495, 10'd466, 4'd3, 3'd1);

    wire [1:0] slot1 = (x1 < 10'd264) ? 2'd0 : (x1 < 10'd376) ? 2'd1 : 2'd2;
    wire [9:0] sx0 = (slot1 == 2'd0) ? 10'd160 : (slot1 == 2'd1) ? 10'd272 : 10'd384;
    wire in_slot = (scr1 == 3'd0) && in_rbox(x1, y1, sx0, 10'd346, sx0 + 10'd95, 10'd441, 4'd2);
    wire slot_bd = (scr1 == 3'd0) && in_rbox_edge(x1, y1, sx0, 10'd346, sx0 + 10'd95, 10'd441, 4'd2, 3'd2);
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

    // Paper name tags on the desk (J5 status, GOOSE, PPEEM)
    wire in_tag    = (scr1 == 3'd0) &&
                     ((x1 >= 10'd10  && x1 <= 10'd140 && y1 >= 10'd349 && y1 <= 10'd370) ||
                      (x1 >= 10'd50  && x1 <= 10'd101 && y1 >= 10'd446 && y1 <= 10'd465) ||
                      (x1 >= 10'd538 && x1 <= 10'd589 && y1 >= 10'd446 && y1 <= 10'd465));
    wire in_tag_sh = (scr1 == 3'd0) &&
                     ((x1 >= 10'd13  && x1 <= 10'd143 && y1 >= 10'd352 && y1 <= 10'd373) ||
                      (x1 >= 10'd53  && x1 <= 10'd104 && y1 >= 10'd449 && y1 <= 10'd468) ||
                      (x1 >= 10'd541 && x1 <= 10'd592 && y1 >= 10'd449 && y1 <= 10'd468));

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
    wire [10:0] cdy = {1'b0, yr1} - {1'b0, mouse_y};
    wire in_cursor_box = mouse_active && (x1 >= mouse_x) && (yr1 >= mouse_y) &&
                         (cdx < 11'd12) && (cdy < 11'd16);
    wire [1:0] cursor_px = in_cursor_box ? cursor_bmp(cdx[3:0], cdy[3:0]) : 2'b00;

    // START: exam cover sheet (punch holes, red margin, ruled lines) + sticky notes on the desk
    wire in_start_sh = (scr1 == 3'd1) && in_rbox(x1, y1, 10'd86, 10'd54, 10'd565, 10'd442, 4'd2);
    wire in_start    = (scr1 == 3'd1) && in_rbox(x1, y1, 10'd80, 10'd48, 10'd559, 10'd436, 4'd2);
    wire start_bd    = (scr1 == 3'd1) && in_rbox_edge(x1, y1, 10'd80, 10'd48, 10'd559, 10'd436, 4'd2, 3'd1);
    wire start_cta   = (scr1 == 3'd1) && in_rbox(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd3);
    wire start_cta_bd = (scr1 == 3'd1) && in_rbox_edge(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd3, 3'd2);
    wire start_margin = (x1 == 10'd150 || x1 == 10'd152);
    wire [9:0] hole_cy = (y1 < 10'd181) ? 10'd120 : (y1 < 10'd303) ? 10'd242 : 10'd364;
    wire start_hole  = (x1 >= 10'd100 && x1 <= 10'd124) && (oct_d(x1, y1, 10'd112, hole_cy) <= 10'd7);

    // Red-pen circle: around the A of the title (START), the final grade (GAME OVER), the A (WIN)
    wire [9:0] ring_cx = (scr1 == 3'd1) ? 10'd376 : (scr1 == 3'd3) ? 10'd372 : 10'd408;
    wire [9:0] ring_cy = (scr1 == 3'd1) ? 10'd91  : (scr1 == 3'd3) ? 10'd215 : 10'd123;
    wire [9:0] ring_r  = (scr1 == 3'd3) ? 10'd9 : 10'd15;
    wire [9:0] ring_d  = oct_d(x1, y1, ring_cx, ring_cy);
    wire pen_ring1     = (scr1 == 3'd1 || scr1 == 3'd3 || scr1 == 3'd4) &&
                         (ring_d >= ring_r) && (ring_d <= ring_r + 10'd1);

    // Decorative 16x16 sticky notes on the desk around the START sheet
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

    // QUIZ: pop-quiz sheet + 4 toggle switches
    wire in_quiz_sh = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd102, 10'd86, 10'd549, 10'd406, 4'd2);
    wire in_quiz    = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd96, 10'd80, 10'd543, 10'd400, 4'd2);
    wire quiz_bd    = (scr1 == 3'd2) && in_rbox_edge(x1, y1, 10'd96, 10'd80, 10'd543, 10'd400, 4'd2, 3'd1);
    wire quiz_bar_bg = in_quiz && (x1 >= 10'd136 && x1 < 10'd504 && y1 >= 10'd312 && y1 <= 10'd322);
    wire [9:0] qbar_w = {3'd0, quiz_time} * 10'd24; // 15*24 = 360
    wire quiz_bar_fg = quiz_bar_bg && ((x1 - 10'd136) < qbar_w);
    wire quiz_cta    = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd3);
    wire quiz_cta_bd = (scr1 == 3'd2) && in_rbox_edge(x1, y1, 10'd188, 10'd330, 10'd451, 10'd358, 4'd3, 3'd2);
    wire in_gbadge  = (scr1 == 3'd2) && in_rbox(x1, y1, 10'd520, 10'd10, 10'd591, 10'd38, 4'd2);
    wire gbadge_bd  = (scr1 == 3'd2) && in_rbox_edge(x1, y1, 10'd520, 10'd10, 10'd591, 10'd38, 4'd2, 3'd2);

    // 4 visual switches (x=264, 296, 328, 360; y=218..245)
    wire [1:0] sw_i = (x1 < 10'd292) ? 2'd0 : (x1 < 10'd324) ? 2'd1 : (x1 < 10'd356) ? 2'd2 : 2'd3;
    wire [9:0] sw_x0 = 10'd264 + ({8'd0, sw_i} << 5);
    wire in_sw_vis = (scr1 == 3'd2) && (x1 >= 10'd264 && x1 < 10'd380 && y1 >= 10'd218 && y1 <= 10'd245) &&
                     (x1 < sw_x0 + 10'd20);
    wire sw_bd     = in_sw_vis && (x1 == sw_x0 || x1 == sw_x0 + 10'd19 || y1 == 10'd218 || y1 == 10'd245);
    wire sw_is_on  = qans[2'd3 - sw_i];
    wire sw_knob   = in_sw_vis && (x1 >= sw_x0 + 10'd3 && x1 <= sw_x0 + 10'd16) &&
                     (sw_is_on ? (y1 >= 10'd221 && y1 <= 10'd230) : (y1 >= 10'd233 && y1 <= 10'd242));

    // GAME OVER report card & WIN certificate
    wire in_over_sh = (scr1 == 3'd3) && in_rbox(x1, y1, 10'd146, 10'd118, 10'd505, 10'd350, 4'd2);
    wire in_over    = (scr1 == 3'd3) && in_rbox(x1, y1, 10'd140, 10'd112, 10'd499, 10'd344, 4'd2);
    wire over_bd    = (scr1 == 3'd3) && in_rbox_edge(x1, y1, 10'd140, 10'd112, 10'd499, 10'd344, 4'd2, 3'd1);

    wire in_win_sh  = (scr1 == 3'd4) && in_rbox(x1, y1, 10'd118, 10'd94, 10'd533, 10'd370, 4'd2);
    wire in_win     = (scr1 == 3'd4) && in_rbox(x1, y1, 10'd112, 10'd88, 10'd527, 10'd364, 4'd2);
    wire win_bd     = (scr1 == 3'd4) && in_rbox_edge(x1, y1, 10'd112, 10'd88, 10'd527, 10'd364, 4'd2, 3'd3);
    wire win_inner  = (scr1 == 3'd4) && in_rbox_edge(x1, y1, 10'd118, 10'd94, 10'd521, 10'd358, 4'd2, 3'd1);

    wire win_stars_a = (scr1 == 3'd4) && !in_win && (
                       diamond(x1, y1, 10'd56,  10'd72,  3'd5) ||
                       diamond(x1, y1, 10'd72,  10'd384, 3'd5) ||
                       diamond(x1, y1, 10'd180, 10'd42,  3'd4));
    wire win_stars_b = (scr1 == 3'd4) && !in_win && (
                       diamond(x1, y1, 10'd584, 10'd92,  3'd6) ||
                       diamond(x1, y1, 10'd568, 10'd368, 3'd6) ||
                       diamond(x1, y1, 10'd460, 10'd424, 3'd4));

    // Cutscene card, aura, energy beam & club smash impact
    wire in_cut_sh       = is_cut1 && in_rbox(x1, y1, 10'd134, 10'd80,  10'd517, 10'd401, 4'd2);
    wire in_cut_box      = in_cut_card1 && in_rbox(x1, y1, 10'd128, 10'd74, 10'd511, 10'd395, 4'd2);
    wire cut_bd          = in_cut_card1 && in_rbox_edge(x1, y1, 10'd128, 10'd74, 10'd511, 10'd395, 4'd2, 3'd3);
    wire cut_hdr         = in_cut_box && (y1 < 10'd114);
    wire in_cut_scorebox = is_cut1 && in_rbox(x1, y1, 10'd160, 10'd286, 10'd479, 10'd376, 4'd2);
    wire cut_score_bd    = is_cut1 && in_rbox_edge(x1, y1, 10'd160, 10'd286, 10'd479, 10'd376, 4'd2, 3'd2);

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

    // ---------------- Desk decorations (modern desk theme) ----------------
    // Pencil lying horizontally, pointing right: 9 px tall, eraser + ferrule + body + sharpened tip
    function [12:0] pencil_px;   // {on, rgb}
        input [9:0] lx;          // 0 .. len-1
        input [3:0] ly;          // 0 .. 8
        input [9:0] len;
        input [1:0] mode;        // 0 = yellow, 1 = red (hurry), 2 = grey (timer off)
        reg [9:0] t;
        reg [3:0] dyy, lim;
        reg [11:0] c_out, c_lt, c_md, c_dk;
        begin
            pencil_px = 13'd0;
            c_out = (mode == 2'd1) ? 12'ha22 : (mode == 2'd2) ? 12'haab : 12'hb80;
            c_lt  = (mode == 2'd1) ? 12'hf99 : (mode == 2'd2) ? 12'heef : 12'hfe8;
            c_md  = (mode == 2'd1) ? 12'hf55 : (mode == 2'd2) ? 12'hdde : 12'hfd4;
            c_dk  = (mode == 2'd1) ? 12'hd33 : (mode == 2'd2) ? 12'hccd : 12'hec3;
            dyy = (ly > 4'd4) ? (ly - 4'd4) : (4'd4 - ly);
            t = 10'd0; lim = 4'd0;
            if (lx < len) begin
                if (lx < 10'd5) begin                                   // eraser
                    if (!((lx == 10'd0) && (ly == 4'd0 || ly == 4'd8)))
                        pencil_px = {1'b1, (lx == 10'd0 || ly == 4'd0 || ly == 4'd8) ? 12'hc78 :
                                           ((mode == 2'd2) ? 12'hddd : 12'hfab)};
                end else if (lx < 10'd8) begin                          // metal ferrule
                    pencil_px = {1'b1, (ly == 4'd0 || ly == 4'd8) ? 12'h778 : (lx == 10'd6) ? 12'h99a : 12'hccd};
                end else if (lx + 10'd10 < len) begin                   // painted body
                    pencil_px = {1'b1, (ly == 4'd0 || ly == 4'd8) ? c_out : (ly <= 4'd2) ? c_lt : (ly <= 4'd5) ? c_md : c_dk};
                end else begin                                          // sharpened tip
                    t = lx + 10'd10 - len;                              // 0..9
                    lim = (4'd9 - t[3:0]) >> 1;
                    if (dyy <= lim)
                        pencil_px = {1'b1, (t >= 10'd7) ? 12'h444 : (dyy == lim) ? 12'hca8 : 12'hfdb};
                end
            end
        end
    endfunction

    // 11x11 star sticker (drawn 2x)
    function star11; input [3:0] lx, ly;
        reg [10:0] r;
        begin
            case (ly)
                4'd0:  r = 11'b00000100000;
                4'd1:  r = 11'b00000100000;
                4'd2:  r = 11'b00001110000;
                4'd3:  r = 11'b11111111111;
                4'd4:  r = 11'b01111111110;
                4'd5:  r = 11'b00111111100;
                4'd6:  r = 11'b00011111000;
                4'd7:  r = 11'b00111111100;
                4'd8:  r = 11'b00111011100;
                4'd9:  r = 11'b01110001110;
                4'd10: r = 11'b01000000010;
                default: r = 11'd0;
            endcase
            star11 = (lx <= 4'd10) ? r[4'd10 - lx] : 1'b0;
        end
    endfunction

    // 9x12 student walking along the grade road (colour index per pixel, 0 = transparent)
    function [2:0] stu_px;
        input [3:0] lx, ly;
        input stride;
        input [2:0] lvl;          // grade: the goose collects one more school item per grade
        reg [26:0] r;
        reg [2:0]  c;
        begin
            case (ly)
                // the goose (the player's student), facing right: 1 outline, 2 white, 3 grey, 4 orange, 6 eye
                4'd0:  r = 27'o000011100; // ....111..
                4'd1:  r = 27'o000122610; // ...12261.
                4'd2:  r = 27'o000122244; // ...122244
                4'd3:  r = 27'o000012210; // ....1221.
                4'd4:  r = 27'o000012100; // ....121..
                4'd5:  r = 27'o100012210; // 1...1221.
                4'd6:  r = 27'o121112210; // 12111221.
                4'd7:  r = 27'o122222221; // 122222221
                4'd8:  r = 27'o012233210; // .1223321.
                4'd9:  r = 27'o001111100; // ..11111..
                4'd10: r = stride ? 27'o004000400 : 27'o000404000; // ..4...4.. / ...4.4...
                4'd11: r = stride ? 27'o044000440 : 27'o004404400; // .44...44. / ..44.44..
                default: r = 27'd0;
            endcase
            c = (lx <= 4'd8) ? r[3*(4'd8 - lx) +: 3] : 3'd0;
            // D+: backpack (5, red; gold in grade A), C+: blue necktie (7), B+: sunglasses (6)
            if (lvl >= 3'd1 && (((ly == 4'd4 || ly == 4'd6) && (lx == 4'd2 || lx == 4'd3)) ||
                                (ly == 4'd5 && lx >= 4'd1 && lx <= 4'd3)))
                c = 3'd5;
            if (lvl >= 3'd2 && lx == 4'd5 && ly >= 4'd4 && ly <= 4'd6)
                c = 3'd7;
            if (lvl >= 3'd3 && ly == 4'd1 && lx >= 4'd5 && lx <= 4'd7)
                c = 3'd6;
            stu_px = c;
        end
    endfunction

    // move timer = pencil that gets shorter (6 px per second), grey when the timer is off
    wire [9:0] tp_len  = (grade >= 3'd1) ? (10'd18 + {4'd0, move_time} * 10'd6) : 10'd138;
    wire in_tp_box     = (scr1 == 3'd0) && (x1 >= 10'd24 && x1 < 10'd164 && y1 >= 10'd162 && y1 <= 10'd170);
    wire [12:0] tp_px  = pencil_px(x1 - 10'd24, y1[3:0] - 4'd2, tp_len,
                                   (grade == 3'd0) ? 2'd2 : (move_hurry && anim_cnt[3]) ? 2'd1 : 2'd0);

    // ice timer = melting ice cube (3 px per second) with a growing puddle
    wire [9:0] ic_w    = {4'd0, ice_time} * 10'd3;
    wire in_ic_row     = (scr1 == 3'd0) && has_ice && (x1 >= 10'd24 && x1 < 10'd144);
    wire [9:0] ic_lx   = x1 - 10'd24;
    wire ic_block      = in_ic_row && (y1 >= 10'd225 && y1 <= 10'd234) && (ic_lx < ic_w) &&
                         !((ic_lx == 10'd0 || ic_lx + 10'd1 == ic_w) && (y1 == 10'd225 || y1 == 10'd234));
    wire ic_edge       = ic_block && (ic_lx == 10'd0 || ic_lx + 10'd1 == ic_w || y1 == 10'd225 || y1 == 10'd234);
    wire ic_shine      = ic_block && ((y1 == 10'd227 && ic_lx >= 10'd2 && ic_lx < 10'd10) ||
                                      (ic_lx == 10'd2 && y1 >= 10'd227 && y1 <= 10'd230));
    wire ic_puddle     = in_ic_row && (y1 == 10'd235 || y1 == 10'd236) && (ic_lx + 10'd4 >= ic_w);

    // pencil lying on the desk under the REPORT CARD
    wire in_dp_box     = (scr1 == 3'd0) && (x1 >= 10'd20 && x1 < 10'd130 && y1 >= 10'd329 && y1 <= 10'd337);
    wire [12:0] dp_px  = pencil_px(x1 - 10'd20, y1[3:0] - 4'd9, 10'd110, 2'd0);
    wire dp_sh         = (scr1 == 3'd0) && (x1 >= 10'd23 && x1 < 10'd128 && y1 >= 10'd338 && y1 <= 10'd339);

    // paper clip on the REPORT CARD, binder clip on the CHEAT SHEET
    wire clip_o  = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd148, 10'd56, 10'd159, 10'd86, 4'd4, 3'd2);
    wire clip_i  = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd151, 10'd61, 10'd156, 10'd81, 4'd2, 3'd2) &&
                   !(y1 < 10'd66 && x1 >= 10'd155);
    wire bc_body = (scr1 == 3'd0) && (x1 >= 10'd590 && x1 <= 10'd615 && y1 >= 10'd59 && y1 <= 10'd70) &&
                   !(y1 == 10'd59 && (x1 < 10'd592 || x1 > 10'd613));
    wire bc_hdl  = (scr1 == 3'd0) && (y1 >= 10'd53 && y1 <= 10'd58) &&
                   ((x1 == 10'd594 || x1 == 10'd599 || x1 == 10'd606 || x1 == 10'd611) ||
                    (y1 == 10'd53 && ((x1 >= 10'd594 && x1 <= 10'd599) || (x1 >= 10'd606 && x1 <= 10'd611))));

    // washi tape across the two top corners of the board sheet
    wire signed [10:0] wt_lx = $signed({1'b0, x1}) - 11'sd184;
    wire signed [10:0] wt_rx = $signed({1'b0, x1}) - 11'sd453;
    wire signed [10:0] wt_y  = $signed({1'b0, y1}) - 11'sd56;
    wire signed [10:0] wl_a  = wt_lx - wt_y;
    wire signed [10:0] wl_p  = wt_lx + wt_y;
    wire signed [10:0] wr_a  = wt_rx + wt_y;
    wire signed [10:0] wr_p  = wt_rx - wt_y;
    wire tape_l  = (scr1 == 3'd0) && (y1 >= 10'd52) && (wl_p >= -11'sd7) && (wl_p <= 11'sd7) &&
                   (wl_a >= -11'sd24) && (wl_a <= 11'sd14);
    wire tape_r  = (scr1 == 3'd0) && (y1 >= 10'd52) && (wr_p >= -11'sd7) && (wr_p <= 11'sd7) &&
                   (wr_a >= -11'sd14) && (wr_a <= 11'sd24);
    wire [11:0] tape_rgb = (tape_l ? wl_a[2] : wr_a[2]) ? 12'hfbc : 12'hfde;

    // ruler and eraser on the desk (right)
    wire in_ruler   = (scr1 == 3'd0) && (x1 >= 10'd502 && x1 <= 10'd630 && y1 >= 10'd330 && y1 <= 10'd343);
    wire [9:0] rl_x = x1 - 10'd506;
    wire ruler_bd   = in_ruler && (x1 == 10'd502 || x1 == 10'd630 || y1 == 10'd330 || y1 == 10'd343);
    wire ruler_tick = in_ruler && (x1 >= 10'd506 && x1 <= 10'd626) && (rl_x[2:0] == 3'd0) &&
                      (y1 <= ((rl_x[4:0] == 5'd0) ? 10'd337 : (rl_x[3:0] == 4'd0) ? 10'd335 : 10'd333));
    wire ruler_sh   = (scr1 == 3'd0) && (x1 >= 10'd504 && x1 <= 10'd632 && y1 >= 10'd344 && y1 <= 10'd345);
    wire in_eraser  = (scr1 == 3'd0) && in_rbox(x1, y1, 10'd556, 10'd350, 10'd597, 10'd362, 4'd2);
    wire eraser_bd  = (scr1 == 3'd0) && in_rbox_edge(x1, y1, 10'd556, 10'd350, 10'd597, 10'd362, 4'd2, 3'd1);
    wire eraser_sh  = (scr1 == 3'd0) && (x1 >= 10'd558 && x1 <= 10'd599 && y1 >= 10'd363 && y1 <= 10'd364);

    // red check mark on every grade already passed (journey bar)
    wire [9:0] ck_u = x1 - (jx0 + 10'd18);
    wire [9:0] ck_v = y1 - 10'd4;
    wire jcheck = (scr1 == 3'd0) && (x1 >= 10'd334 && x1 < 10'd526) && (jbox_i < grade) &&
                  (x1 >= jx0 + 10'd18) && (x1 <= jx0 + 10'd29) && (y1 >= 10'd4) && (y1 <= 10'd14) &&
                  (((ck_u <= 10'd4) && (ck_v == ck_u + 10'd4 || ck_v == ck_u + 10'd5)) ||
                   ((ck_u >= 10'd4) && (ck_u + ck_v == 10'd12 || ck_u + ck_v == 10'd13)));

    // "PASSED" rubber stamp on the REPORT CARD while a promotion is shown
    wire in_stamp = stamp_on && (scr1 == 3'd0) && in_rbox(x1, y1, 10'd22, 10'd93, 10'd89, 10'd113, 4'd2);
    wire stamp_bd = stamp_on && (scr1 == 3'd0) &&
                    (in_rbox_edge(x1, y1, 10'd22, 10'd93, 10'd89, 10'd113, 4'd2, 3'd2) ||
                     in_rbox_edge(x1, y1, 10'd25, 10'd96, 10'd86, 10'd110, 4'd1, 3'd1));

    // star stickers next to the score slip for 2+ lines (3rd star for 3+)
    wire [9:0] st1x = x1 - 10'd186, st1y = y1 - 10'd150;
    wire [9:0] st2x = x1 - 10'd424, st2y = y1 - 10'd196;
    wire [9:0] st3x = x1 - 10'd424, st3y = y1 - 10'd148;
    wire star_on = show_pop && (fx_lines >= 5'd2) && (
        ((x1 >= 10'd186 && x1 < 10'd208 && y1 >= 10'd150 && y1 < 10'd172) && star11(st1x[4:1], st1y[4:1])) ||
        ((x1 >= 10'd424 && x1 < 10'd446 && y1 >= 10'd196 && y1 < 10'd218) && star11(st2x[4:1], st2y[4:1])) ||
        ((fx_lines >= 5'd3) && (x1 >= 10'd424 && x1 < 10'd446 && y1 >= 10'd148 && y1 < 10'd170) && star11(st3x[4:1], st3y[4:1])));

    // ---------------- Student walking along the grade road (header strip) ----------------
    // Drawn 2x (18 x 24 px, y 34..57): it stands in front of the header strip, just under the grade boxes.
    // Target x = box centre of the current grade + progress towards the next grade (0..39 px, 0..23 in A
    // so it stops before the professor), computed in a 3-stage pipeline; the student then walks
    // 1 px every 2 frames to the target.
    //   F 0..150, D 150..400, C 400..750, B 750..1200, A 1200..2000 (k = 40 * 1024 / span, A: 24 * 1024 / 800)
    wire [13:0] wk_lo   = (grade == 3'd0) ? 14'd0   : (grade == 3'd1) ? 14'd150 :
                          (grade == 3'd2) ? 14'd400 : (grade == 3'd3) ? 14'd750 : 14'd1200;
    wire [9:0]  wk_span = (grade == 3'd0) ? 10'd150 : (grade == 3'd1) ? 10'd250 :
                          (grade == 3'd2) ? 10'd350 : (grade == 3'd3) ? 10'd450 : 10'd800;
    wire [8:0]  wk_kw   = (grade == 3'd0) ? 9'd273  : (grade == 3'd1) ? 9'd164 :
                          (grade == 3'd2) ? 9'd117  : (grade == 3'd3) ? 9'd91  : 9'd30;
    wire [13:0] wk_raw  = (score > wk_lo) ? (score - wk_lo) : 14'd0;
    reg  [9:0]  wk_diff, wk_base_a, wk_base_b, wk_tgt, wk_x;
    reg  [8:0]  wk_k;
    reg  [18:0] wk_prod;
    reg         wk_div;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wk_diff <= 10'd0; wk_k <= 9'd0; wk_base_a <= 10'd339; wk_base_b <= 10'd339;
            wk_prod <= 19'd0; wk_tgt <= 10'd339; wk_x <= 10'd339; wk_div <= 1'b0;
        end else begin
            wk_diff   <= (wk_raw > {4'd0, wk_span}) ? wk_span : wk_raw[9:0];
            wk_k      <= wk_kw;
            wk_base_a <= 10'd339 + ({7'd0, grade} * 10'd40);
            wk_prod   <= wk_diff * wk_k;
            wk_base_b <= wk_base_a;
            wk_tgt    <= wk_base_b + {1'b0, wk_prod[18:10]};
            if (screen == 5'd13) begin
                wk_x <= wk_tgt;                                  // new game: start at the F box
            end else if (frame_tk) begin
                wk_div <= ~wk_div;
                if (wk_div) begin
                    if (wk_x < wk_tgt)      wk_x <= wk_x + 10'd1;
                    else if (wk_x > wk_tgt) wk_x <= wk_x - 10'd1;
                end
            end
        end
    end
    wire wk_moving = (wk_x != wk_tgt);
    wire wk_left   = (wk_tgt < wk_x);
    wire [9:0] wk_dx = x1 - wk_x;
    wire in_wk_box = (scr1 == 3'd0) && (x1 >= wk_x) && (wk_dx < 10'd18) && (y1 >= 10'd34) && (y1 <= 10'd57);
    wire [3:0] wk_lx = wk_left ? (4'd8 - wk_dx[4:1]) : wk_dx[4:1];
    wire [9:0] wk_y  = y1 - 10'd34;
    wire [3:0] wk_ly = wk_y[4:1];                              // 2x: 34..57 -> 0..11
    // soft shadow under the feet
    wire wk_shadow = (scr1 == 3'd0) && (y1 == 10'd58) && (x1 >= wk_x + 10'd2) && (x1 < wk_x + 10'd16);
    wire [2:0] wk_ci = in_wk_box ? stu_px(wk_lx, wk_ly, wk_moving && wk_x[2], grade) : 3'd0;
    wire [11:0] wk_rgb = (wk_ci == 3'd1) ? 12'h334 : (wk_ci == 3'd2) ? 12'hfff :
                         (wk_ci == 3'd3) ? 12'hbbc : (wk_ci == 3'd4) ? 12'hf92 :
                         (wk_ci == 3'd5) ? ((grade == 3'd4) ? 12'hfc2 : 12'hc23) :
                         (wk_ci == 3'd6) ? 12'h111 : (wk_ci == 3'd7) ? 12'h25a : 12'h334;

    // ---------------- Gold star stickers on the REPORT CARD (one per grade passed) ----------------
    wire [1:0] sk_i  = (x1 < 10'd108) ? 2'd0 : (x1 < 10'd120) ? 2'd1 : (x1 < 10'd132) ? 2'd2 : 2'd3;
    wire [9:0] sk_x0 = (sk_i == 2'd0) ? 10'd96 : (sk_i == 2'd1) ? 10'd108 : (sk_i == 2'd2) ? 10'd120 : 10'd132;
    wire [9:0] sk_lx = x1 - sk_x0;
    wire [9:0] sk_ly = y1 - 10'd83;
    wire sticker_on  = (scr1 == 3'd0) && (x1 >= 10'd96 && x1 < 10'd143 && y1 >= 10'd83 && y1 <= 10'd93) &&
                       star11(sk_lx[3:0], sk_ly[3:0]);
    wire sticker_got = ({1'b0, sk_i} < grade);

    // ---------------- GAME OVER: the teacher grades the paper ----------------
    // lines are written in one by one, the grade is circled in red pen, then a GRADED stamp slams down
    // timing (frames): row 13 from 6, circle 24..46, row 15 from 30, row 17 from 50,
    //                  stamp 72..77 (lands at 78), row 19 at 84 -> done in about 1.4 s
    wire [7:0] ov_t13 = (over_t > 8'd6)  ? (over_t - 8'd6)  : 8'd0;
    wire [7:0] ov_t15 = (over_t > 8'd30) ? (over_t - 8'd30) : 8'd0;
    wire [7:0] ov_t17 = (over_t > 8'd50) ? (over_t - 8'd50) : 8'd0;
    wire [6:0] ov_col = (cc1 >= 7'd29) ? (cc1 - 7'd29) : 7'd0;
    wire over_hide = (scr1 == 3'd3) &&
                     (((cr1 == 5'd13) && ({1'b0, ov_col} >= ov_t13)) ||
                      ((cr1 == 5'd15) && ({1'b0, ov_col} >= ov_t15)) ||
                      ((cr1 == 5'd17) && ({1'b0, ov_col} >= ov_t17)) ||
                      ((cr1 == 5'd19) && (over_t < 8'd84)));
    // red-pen circle drawn clockwise from 12 o'clock (pseudo angle 0..127)
    wire rg_r = (x1 >= ring_cx);
    wire rg_b = (y1 >= ring_cy);
    wire [9:0] rg_ax = rg_r ? (x1 - ring_cx) : (ring_cx - x1);
    wire [9:0] rg_ay = rg_b ? (y1 - ring_cy) : (ring_cy - y1);
    wire [1:0] rg_q  = (rg_r && !rg_b) ? 2'd0 : (rg_r && rg_b) ? 2'd1 : (!rg_r && rg_b) ? 2'd2 : 2'd3;
    wire [5:0] rg_t  = rg_q[0] ? (rg_ay[5:0] + 6'd12 - rg_ax[5:0]) : (rg_ax[5:0] + 6'd12 - rg_ay[5:0]);
    wire [6:0] rg_ang = {rg_q, rg_t[4:0]};
    wire [9:0] rg_p  = (over_t >= 8'd46) ? 10'd200 : (over_t > 8'd24) ? ({2'd0, over_t - 8'd24} * 10'd6) : 10'd0;
    wire ring_shown  = (scr1 != 3'd3) || ({3'd0, rg_ang} < rg_p);
    // GRADED stamp (x 400..479, y 220..243); it lands at frame 78, bigger and paler just before
    wire [9:0] gs_k  = (over_t >= 8'd72 && over_t < 8'd78) ? ({2'd0, 8'd78 - over_t} << 1) : 10'd0;
    wire gs_on       = (scr1 == 3'd3) && (over_t >= 8'd72);
    wire gs_landed   = (over_t >= 8'd78);
    // a new best score turns it into a two-line NEW / RECORD! stamp (x 396..475, y 220..259)
    wire [9:0] gs_x0 = new_rec ? 10'd396 : 10'd400;
    wire [9:0] gs_x1 = new_rec ? 10'd475 : 10'd479;
    wire [9:0] gs_y1 = new_rec ? 10'd259 : 10'd243;
    wire in_gstamp   = gs_on && in_rbox(x1, y1, gs_x0 - gs_k, 10'd220 - gs_k, gs_x1 + gs_k, gs_y1 + gs_k, 4'd2);
    wire gstamp_bd   = gs_on && (in_rbox_edge(x1, y1, gs_x0 - gs_k, 10'd220 - gs_k, gs_x1 + gs_k, gs_y1 + gs_k, 4'd2, 3'd2) ||
                                 (gs_landed && in_rbox_edge(x1, y1, gs_x0 + 10'd3, 10'd223, gs_x1 - 10'd3, gs_y1 - 10'd3, 4'd1, 3'd1)));

    // START cover sheet: score box (top right) and NAME / ID lines
    wire cover_box   = (scr1 == 3'd1) && in_rbox_edge(x1, y1, 10'd456, 10'd58, 10'd543, 10'd110, 4'd2, 3'd2);
    wire cover_lines = (scr1 == 3'd1) && (y1 == 10'd429) &&
                       ((x1 >= 10'd208 && x1 <= 10'd360) || (x1 >= 10'd408 && x1 <= 10'd536));

    // Text color helpers
    wire [6:0] jcur_cc  = 7'd43 + ({4'd0, grade} * 7'd5);       // current grade box on the header strip
    wire tray_txt       = (y1 >= 10'd336 && y1 <= 10'd466 && x1 >= 10'd144 && x1 <= 10'd495);

    // Final RGB mux
    reg [11:0] rgb;
    always @(*) begin
        rgb = desk_rgb;

        if (scr1 == 3'd4) begin
            if (win_stars_a) rgb = anim_cnt[4] ? 12'hf8c : 12'hfd3;
            if (win_stars_b) rgb = anim_cnt[4] ? 12'hfd3 : 12'hf8c;
        end

        // exam header strip (PLAY + QUIZ)
        if (in_top_sh) rgb = C_SHADOW;
        if (in_top_bar) begin
            if (top_border)        rgb = C_EDGE;
            else if (top_red_line) rgb = 12'hf99;
            else if (score_blank)  rgb = C_PENCIL;
            else                   rgb = C_SHEET;
        end

        // START screen: exam cover sheet
        if (scr1 == 3'd1) begin
            if (dec_on) rgb = note_tile(dec_col, {1'b0, dec_lx}, {1'b0, dec_ly}, 6'd16);
            if (in_start_sh) rgb = C_SHADOW;
            if (in_start) begin
                if (start_bd)          rgb = C_EDGE;
                else if (start_hole)   rgb = 12'h8ab;
                else if (start_margin) rgb = 12'hf99;
                else if (ruled1 && y1 >= 10'd127 && y1 <= 10'd420) rgb = C_RULE;
                else                   rgb = C_SHEET;
            end
            if (in_start && x1 >= 10'd220 && x1 <= 10'd419 && y1 >= 10'd113 && y1 <= 10'd115)
                rgb = C_RED; // red-pen title underline
            if (pen_ring1) rgb = C_RED;
            if (cover_box || cover_lines) rgb = C_INK;
            if (start_cta) rgb = start_cta_bd ? C_INK : (anim_cnt[4] ? C_HL : C_HL2);
        end

        // PLAY screen
        if (scr1 == 3'd0) begin
            // journey F > D > C > B > A: passed = green, current = red-pen box, future = pencil
            if (in_jlink) rgb = C_PENCIL;
            if (in_jbox) begin
                if (jbox_i < grade)       rgb = jbox_bd ? C_GREEN  : C_GREEN_L;
                else if (jbox_i == grade) rgb = jbox_bd ? C_RED    : C_RED_L;
                else                      rgb = jbox_bd ? C_PENCIL : C_SHEET;
            end

            // REPORT CARD (left)
            if (in_stat_sh) rgb = C_SHADOW;
            if (in_stat) begin
                if (stat_border)        rgb = C_EDGE;
                else if (y1 < 10'd80)   rgb = 12'hdef;
                else if (y1 == 10'd80)  rgb = 12'h9bd;
                else if (ruled1)        rgb = C_RULE;
                else                    rgb = C_SHEET;
            end
            if (sticker_on) rgb = sticker_got ? ((sk_lx[3:0] + sk_ly[3:0] == 4'd5) ? 12'hffc : 12'hfb1) : 12'hdde;
            // move timer pencil, melting ice cube
            if (in_tp_box && tp_px[12]) rgb = tp_px[11:0];
            if (ic_puddle) rgb = 12'hbdf;
            if (ic_block)  rgb = ic_edge ? C_ICE : ic_shine ? 12'hfff : 12'hcef;
            // helper buttons: yellow sticky tabs when available, red while the hammer is active
            if (in_hbtn_s) rgb = hbtn_s_bd ? ((shuf_cnt != 2'd0) ? C_INK : 12'hbbc)
                                           : ((shuf_cnt != 2'd0) ? (hb_blink ? 12'hf96 : C_HL) : 12'hdde);
            if (in_hbtn_h) rgb = hbtn_h_bd ? (is_hammer1 ? (anim_cnt[3] ? C_RED : C_ORANGE) : (ham_cnt != 2'd0) ? C_INK : 12'hbbc)
                                           : (is_hammer1 ? C_RED_L : (ham_cnt != 2'd0) ? (hb_blink ? 12'hf96 : C_HL) : 12'hdde);

            // CHEAT SHEET (right)
            if (in_leg_sh) rgb = C_SHADOW;
            if (in_leg) begin
                if (leg_border)         rgb = C_EDGE;
                else if (y1 < 10'd80)   rgb = 12'hdfe;
                else if (y1 == 10'd80)  rgb = 12'h9cb;
                else if (ruled1)        rgb = C_RULE;
                else                    rgb = C_SHEET;
            end
            if (in_leg_ice) begin
                if (lg_edge) rgb = C_ICE;
                else if (lg_x == 5'd2 || lg_x == 5'd17 || lg_y == 5'd2 || lg_y == 5'd17) rgb = 12'hfff;
                else if ((lg_x + lg_y) == 5'd7 || (lg_x + lg_y) == 5'd8 ||
                         (lg_x + lg_y) == 5'd28 || (lg_x + lg_y) == 5'd29) rgb = 12'hfff;
                else rgb = (x1[0] ^ y1[0]) ? C_FROST : C_CELL;
            end
            if (in_leg_green) rgb = lg_edge ? C_GREEN : ((x1[0] ^ y1[0]) ? 12'hbeb : C_CELL);
            if (in_leg_red)   rgb = lg_edge ? C_RED   : ((x1[0] ^ y1[0]) ? 12'hfbb : C_CELL);

            // graph-paper board sheet; its frame flashes for clears, predictions and rotation
            if (in_board_sh) rgb = C_SHADOW;
            if (in_board_frm) begin
                if (board_frm_bd)
                    rgb = (scr_e == 5'd17) ? (fx_phase[1] ? C_RED : 12'hfd3) :
                          any_pred ? (anim_cnt[3] ? 12'hfd3 : 12'h9e6) :
                          rot_warn ? (anim_cnt[3] ? C_RED : C_ORANGE) : C_PENCIL;
                else rgb = C_SHEET;
            end

            if (inb1) begin
                // graph paper cell (darker centre lines help counting)
                if (cx1 == 5'd0 || cy1 == 5'd0 || (bcol1 == 3'd7 && cx1 == 5'd31) || (brow1 == 3'd7 && cy1 == 5'd31))
                    rgb = rot_warn ? (anim_cnt[3] ? 12'hf63 : 12'hfa5) :
                          ((cx1 == 5'd0 && bcol1 == 3'd4) || (cy1 == 5'd0 && brow1 == 3'd4)) ? 12'h9ac : C_GRID;
                else
                    rgb = C_CELL;

                if (occ_cell1 && nt_inside)
                    rgb = (slap_flash && nt_px == nt_base(cidx1)) ? nt_light(cidx1) : nt_px;

                // Ice: frosted frame + frost dither, the note underneath stays visible
                if (ice_cell1) begin
                    if (edge_d1 <= 5'd1)
                        rgb = C_ICE;
                    else if (edge_d1 == 5'd2)
                        rgb = 12'hfff;
                    else if ((cx1 + cy1) == 6'd12 || (cx1 + cy1) == 6'd13 ||
                             (cx1 + cy1) == 6'd49 || (cx1 + cy1) == 6'd50)
                        rgb = 12'hfff;
                    else if (x1[0] ^ y1[0])
                        rgb = C_FROST;
                end

                // Ice 2: thick double frame with a cross, denser frost (needs two line clears)
                if (ice2[cell_id1]) begin
                    if (edge_d1 <= 5'd3)
                        rgb = (edge_d1 == 5'd2) ? 12'hdff : 12'h38b;
                    else if (cx1 == 5'd6 || cx1 == 5'd25 || cy1 == 5'd6 || cy1 == 5'd25)
                        rgb = C_ICE;
                    else if ((cx1 == cy1 || cx1 + cy1 == 6'd31) && cx1 > 5'd6 && cx1 < 5'd25)
                        rgb = 12'hfff;
                    else if (x1[0] | y1[0])
                        rgb = C_FROST;
                end

                // Hammer target: red-pen X
                if (is_hammer1 && cell_id1 == {cursor_row, cursor_col}) begin
                    if (edge_d1 <= 5'd2)
                        rgb = anim_cnt[3] ? C_RED : C_ORANGE;
                    else if ((cx1 == cy1 || cx1 + cy1 == 6'd31 || cx1 + 5'd1 == cy1 || cx1 + cy1 == 6'd32))
                        rgb = C_RED;
                end

                // Bomb danger highlight behind sprite
                if (bomb_cell1 && edge_d1 >= 5'd2) begin
                    if (bomb_count <= 4'd2 && anim_cnt[4]) rgb = 12'hfaa;
                end

                // Ghost preview: dashed pencil outline + light dither (green = fits, red = cannot fit)
                if (ghost_cell1) begin
                    if (edge_d1 <= 5'd1) begin
                        if (ghost_dash) rgb = ghost_fits ? C_GREEN : C_RED;
                    end else if (x1[0] ^ y1[0])
                        rgb = ghost_fits ? 12'hbeb : 12'hfbb;
                end

                // Line about to clear: highlighter marker over the whole line
                if (pred_cell1) begin
                    if (edge_d1 <= 5'd1)
                        rgb = pred_hl;
                    else if ((cx1 + cy1) == {1'b0, anim_cnt[4:0]})
                        rgb = 12'hfff;
                    else if (!occ_cell1 && !(x1[0] ^ y1[0]))
                        rgb = 12'hff8;
                end

                // Line clear: highlight flash + red-pen strike, then the note shrinks away
                if (fx_cell1) begin
                    if (!fx_phase[4]) begin
                        if (!fx_phase[1])
                            rgb = (rad_c >= 5'd12) ? 12'hfd3 : 12'hffb;
                        else if (rad_c >= 5'd13)
                            rgb = 12'hfd3;
                        if (fx_strike) rgb = C_RED;
                    end else begin
                        rgb = (cx1 == 5'd0 || cy1 == 5'd0) ? C_GRID : C_CELL;
                        if (rad_c <= keep_r) begin
                            if (rad_c == keep_r)
                                rgb = fx_phase[0] ? C_RED : 12'hfd3;
                            else
                                rgb = fx_phase[2] ? 12'hffb : nt_light(cidx1);
                            if (fx_strike) rgb = C_RED;
                        end else if ((dx_c == dy_c) && (dx_c >= keep_r + 5'd1) && (dx_c <= keep_r + 5'd3)) begin
                            rgb = fx_phase[0] ? C_RED : 12'hfd3;
                        end
                    end
                end

                // Keyboard cursor: ink corner brackets
                if (cursor_bracket)
                    rgb = C_INK_D;
            end

            // score slip for a line clear
            if (in_pop_sh)  rgb = 12'hbbc;
            if (in_pop_box) rgb = pop_bd ? C_RED : C_SHEET;
            if (star_on)    rgb = anim_cnt[3] ? 12'hfc2 : 12'hfd5;
            // rotation warning: see-through pale banner with a flashing red / orange edge
            if (in_rot_box) rgb = rot_bd ? (anim_cnt[3] ? C_RED : C_ORANGE) :
                                           {1'b1, rgb[11:9], 1'b1, rgb[7:5], 2'b10, rgb[3:2]};

            // Bottom tray: manila folder + index cards
            if (in_tray_sh)   rgb = C_SHADOW;
            if (in_tray_dock) rgb = tray_dock_bd ? 12'hbbc : 12'hdde;
            if (in_slot) begin
                if (slot_off)           rgb = slot_bd ? 12'hbbb : 12'hddd;
                else if (slot_bd)       rgb = slot_sel ? C_RED : 12'hcba;
                else if (y1 == 10'd357) rgb = 12'hf99;
                else if (ruled1 && y1 > 10'd357) rgb = C_RULE;
                else                    rgb = slot_sel ? 12'hffc : C_SHEET;
            end
            if (tray_tile_on)
                rgb = note_tile(tcol, {1'b0, tsx_rel[3:0]}, {1'b0, tsy_rel[3:0]}, 6'd16);

            // name tags on the desk
            if (in_tag_sh) rgb = C_SHADOW;
            if (in_tag)    rgb = C_SHEET;

            // desk props: pencil, ruler, eraser, clips, washi tape, teacher marks
            if (dp_sh)  rgb = C_SHADOW;
            if (in_dp_box && dp_px[12]) rgb = dp_px[11:0];
            if (ruler_sh) rgb = C_SHADOW;
            if (in_ruler) rgb = ruler_tick ? 12'h355 : ruler_bd ? 12'h7bb : 12'hcfe;
            if (eraser_sh) rgb = C_SHADOW;
            if (in_eraser) begin
                if (eraser_bd) rgb = (x1 < 10'd570) ? 12'hcab : C_INK;
                else rgb = (x1 < 10'd570) ? 12'hfee : (y1 >= 10'd355 && y1 <= 10'd357) ? 12'hfff : 12'h47c;
            end
            if (tape_l || tape_r) rgb = tape_rgb;
            if (clip_o || clip_i) rgb = 12'h889;
            if (bc_hdl)  rgb = 12'haab;
            if (bc_body) rgb = (y1 <= 10'd60) ? 12'h556 : (y1 == 10'd70) ? 12'h223 : 12'h334;
            if (jcheck)  rgb = C_RED;
            if (wk_shadow) rgb = {1'b0, rgb[11:9], 1'b0, rgb[7:5], 1'b0, rgb[3:1]} + 12'h333;
            if (wk_ci != 3'd0) rgb = wk_rgb;
            if (in_stamp) rgb = stamp_bd ? C_RED : ((x1[0] ^ y1[0]) ? 12'hfdd : C_SHEET);
        end

        // QUIZ screen: pop-quiz sheet
        if (scr1 == 3'd2) begin
            if (in_gbadge) rgb = gbadge_bd ? C_RED : C_RED_L;
            if (in_quiz_sh) rgb = C_SHADOW;
            if (in_quiz) begin
                if (quiz_bd)            rgb = C_EDGE;
                else if (y1 < 10'd139)  rgb = C_RED_L;
                else if (y1 <= 10'd141) rgb = C_RED;
                else if (ruled1 && y1 >= 10'd208) rgb = C_RULE;
                else                    rgb = C_SHEET;
            end
            if (in_sw_vis) begin
                if (sw_bd) rgb = C_INK;
                else if (sw_knob) rgb = 12'hfff;
                else rgb = sw_is_on ? C_GREEN : 12'hccd;
            end
            if (quiz_bar_bg) rgb = quiz_bar_fg ? ((quiz_time > 7'd5) ? C_GREEN : (anim_cnt[3] ? C_RED : C_ORANGE)) : 12'hdde;
            if (quiz_cta)    rgb = quiz_cta_bd ? C_INK : (anim_cnt[4] ? C_HL : C_HL2);
        end

        // GAME OVER screen: report card, final grade circled in red
        if (scr1 == 3'd3) begin
            if (in_over_sh) rgb = C_SHADOW;
            if (in_over) begin
                if (over_bd)            rgb = C_EDGE;
                else if (y1 < 10'd181)  rgb = C_RED_L;
                else if (y1 <= 10'd183) rgb = C_RED;
                else if (ruled1)        rgb = C_RULE;
                else                    rgb = C_SHEET;
            end
            if (pen_ring1 && ring_shown) rgb = C_RED;
            if (in_gstamp) rgb = gstamp_bd ? (gs_landed ? C_RED : 12'hf99) :
                                 (gs_landed && (x1[0] ^ y1[0])) ? 12'hfdd : C_SHEET;
            // cardboard "NEED A JOB / HIRE ME :(" sign next to the jobless goose (text from ui_text_rom rows 25-26)
            if (x1 >= 10'd214 && x1 <= 10'd217 && y1 >= 10'd436 && y1 <= 10'd452) rgb = 12'h742;
            if (in_rbox(x1, y1, 10'd168, 10'd394, 10'd263, 10'd437, 4'd2))
                rgb = in_rbox_edge(x1, y1, 10'd168, 10'd394, 10'd263, 10'd437, 4'd2, 3'd2) ? 12'h963 : 12'hdb8;
        end

        // WIN screen: certificate with a gold double frame
        if (scr1 == 3'd4) begin
            if (in_win_sh) rgb = C_SHADOW;
            if (in_win) begin
                if (win_bd)             rgb = 12'hca3;
                else if (win_inner)     rgb = 12'hdb5;
                else if (y1 < 10'd154)  rgb = 12'hfe9;
                else if (y1 == 10'd154) rgb = 12'hdb5;
                else                    rgb = C_CELL;
            end
            if (pen_ring1) rgb = C_RED;
        end

        // Cutscene card (Grade Up = Goose Power! / Demoted = PPeem Club Smash!)
        if (is_cut1) begin
            if (in_cut_sh) rgb = C_SHADOW;
            if (in_cut_box) begin
                if (cut_bd) begin
                    rgb = (cut_mode == 2'd1) ? (fx_phase[1] ? 12'hfd3 : C_GREEN) :
                                               (fx_phase[1] ? C_RED : C_ORANGE);
                end else if (cut_hdr) begin
                    if (y1 >= 10'd111)
                        rgb = (cut_mode == 2'd1) ? C_GREEN : C_RED;
                    else
                        rgb = (cut_mode == 2'd1) ? C_GREEN_L : C_RED_L;
                end else begin
                    rgb = (cut_mode == 2'd1) ? 12'hdef : 12'hfee;
                end
            end
            if (cut_goose_aura) rgb = fx_phase[0] ? 12'hfd3 : 12'h9e6;
            if (cut_goose_beam) rgb = (gd_x < 10'd14) ? 12'hff8 : 12'hfd3;
            if (in_cut_scorebox) begin
                if (cut_score_bd)
                    rgb = (fx_phase >= 5'd16) ? ((cut_mode == 2'd1) ? C_GREEN : C_RED) : C_INK;
                else if (fx_phase >= 5'd16 && fx_phase <= 5'd20)
                    rgb = (cut_mode == 2'd1) ? C_GREEN_L : C_RED_L;
                else
                    rgb = C_SHEET;
            end
        end

        // Info card: what is new at this grade (state 19) as a white sheet with washi tape
        if (is_info1) begin
            if (in_rbox(x1, y1, 10'd102, 10'd70, 10'd549, 10'd421, 4'd2)) rgb = C_SHADOW;
            if (in_rbox(x1, y1, 10'd96, 10'd64, 10'd543, 10'd415, 4'd2)) begin
                if (in_rbox_edge(x1, y1, 10'd96, 10'd64, 10'd543, 10'd415, 4'd2, 3'd1)) rgb = C_EDGE;
                else if (y1 < 10'd110) rgb = 12'hdef;
                else if (ruled1)       rgb = C_RULE;
                else                   rgb = C_SHEET;
            end
            if (x1 >= 10'd280 && x1 <= 10'd359 && y1 >= 10'd56 && y1 <= 10'd73)
                rgb = x1[3] ? 12'hfbc : 12'hfde;
        end
        // No moves left: helper prompt over the board (state 23)
        if (is_stuck1) begin
            if (in_rbox(x1, y1, 10'd186, 10'd134, 10'd459, 10'd239, 4'd2)) rgb = C_SHADOW;
            if (in_rbox(x1, y1, 10'd180, 10'd128, 10'd453, 10'd233, 4'd2)) begin
                if (in_rbox_edge(x1, y1, 10'd180, 10'd128, 10'd453, 10'd233, 4'd2, 3'd3)) rgb = anim_cnt[3] ? C_RED : C_ORANGE;
                else rgb = C_SHEET;
            end
        end

        // Pixel-art sprites
        if (spr_active1 && spr_idx1 != 5'd0)
            rgb = spr_pal(spr_idx1);

        // Impact starburst on top of smash point
        if (cut_smash_core) rgb = 12'hfe6;
        else if (cut_smash_hit) rgb = fx_phase[0] ? 12'hfd3 : 12'hf62;

        // Bomb countdown digit on top of bomb sprite
        if (bomb_dig_pix && !in_cut_card1 && !in_info_card1 && !in_stuck_box1 && !in_pop_box)
            rgb = (bomb_count <= 4'd2 && anim_cnt[4]) ? C_RED : C_INK_D;

        // Text overlays: ink on paper, red pen for warnings and teacher comments
        if (text_pix && scr1 != 3'd5 && !over_hide) begin
            if (stamp_txt)
                rgb = C_RED_T;
            else if (in_info_card1)
                rgb = (cr1 == 5'd7) ? C_RED_T : (cr1 == 5'd22) ? (anim_cnt[4] ? C_GREEN_T : C_INK) : C_INK;
            else if (in_stuck_txt1)
                rgb = (cr1 == 5'd9) ? C_RED_T : C_INK;
            else if (scr1 == 3'd0 && cr1 == 5'd17 && cc1 < 7'd24 && (is_hammer1 || is_stuck1))
                rgb = anim_cnt[3] ? C_RED_T : 12'hc50;
            else if (scr1 == 3'd0 && cr1 == 5'd22 && cc1 < 7'd20 && auto_on)
                rgb = C_RED_T;
            else if (is_cut1 && cr1 == 5'd22 && cc1 >= 7'd23 && cc1 <= 7'd56)
                rgb = (fx_phase >= 5'd16) ? ((cut_mode == 2'd1) ? C_GREEN_T : C_RED_T) : C_INK;
            else if (scr1 == 3'd0 && cr1 == 5'd17 && cc1 < 7'd24 && rot_warn)
                rgb = anim_cnt[3] ? C_RED_T : 12'hc50;
            else if (scr1 == 3'd0 && cr1 == 5'd17 && cc1 < 7'd24 && ice_blocking)
                rgb = 12'h27a;
            else if ((scr1 == 3'd1 && cr1 == 5'd24) || (scr1 == 3'd0 && cr1 == 5'd22 && cc1 < 7'd20))
                rgb = (hid_mode == 2'd1) ? C_GREEN_T : (hid_mode == 2'd2) ? C_RED_T : 12'h778;
            else if (scr1 == 3'd0 && cr1 == 5'd9 && cc1 >= 7'd9 && cc1 <= 7'd11 && move_hurry)
                rgb = anim_cnt[3] ? C_RED_T : C_INK;
            else if (hb_lbl)
                rgb = (hb_right1 ? (ham_cnt != 2'd0) : (shuf_cnt != 2'd0)) ? C_INK : C_PENCIL;
            else if (scr1 == 3'd0 && cr1 == 5'd1 && cc1 == jcur_cc)
                rgb = C_RED_T;
            else if (scr1 == 3'd0 && cr1 == 5'd28 && tray_txt)
                rgb = (txt_ch == 8'h2A) ? C_RED_T : slot_used[slot1] ? C_PENCIL : C_INK;
            else if ((scr1 == 3'd2 && cr1 == 5'd1 && cc1 >= 7'd66) ||
                     (scr1 == 3'd3 && (cr1 == 5'd17 || cr1 == 5'd14 || (cr1 == 5'd13 && cc1 == 7'd46) ||
                                       (cr1 == 5'd15 && cc1 >= 7'd51))) ||
                     (scr1 == 3'd1 && cr1 == 5'd5 && cc1 >= 7'd62 && cc1 <= 7'd65) ||
                     (scr1 == 3'd4 && cr1 == 5'd19) ||
                     (scr1 == 3'd4 && cr1 == 5'd18))
                rgb = C_RED_T;
            else
                rgb = C_INK;
        end
        if (head_pix) begin
            if (show_pop && br1 == 4'd5) rgb = C_RED_T;
            else if (rot_banner && br1 == 4'd5) rgb = anim_cnt[3] ? C_RED_T : C_INK_D;
            else if (is_cut1 && br1 == 4'd2) rgb = (cut_mode == 2'd1) ? C_GREEN_T : C_RED_T;
            else if (is_info1 && br1 == 4'd2) rgb = C_RED_T;
            else if (is_cut1 && br1 == 4'd9)
                rgb = (fx_phase >= 5'd16) ? ((cut_mode == 2'd1) ? C_GREEN_T : C_RED_T) : C_INK_D;
            else if (scr1 == 3'd2 && br1 == 4'd3) rgb = C_RED_T;
            else if (scr1 == 3'd3) rgb = C_RED_T;
            else if (scr1 == 3'd4 && bc1 == 6'd25) rgb = C_RED_T;
            else rgb = C_INK_D;
        end

        // Floating dragged piece sits cleanly above UI before pointer cursor
        if (drag_tile_on)
            rgb = note_tile(dcol, fdx[4:0], fdy[4:0], 6'd32);

        // Page slide: edge of the moving sheet and its shadow on the screen underneath
        if (tr_edge1) rgb = 12'h9ab;
        if (tr_band1) rgb = {rgb[11:8] - {2'd0, rgb[11:10]}, rgb[7:4] - {2'd0, rgb[7:6]}, rgb[3:0] - {2'd0, rgb[3:2]}};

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
