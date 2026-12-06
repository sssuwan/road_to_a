# docs/INTERFACES.md — Module interfaces & shared encodings

Verilog-2001, single 25 MHz `clk`, synchronous/async active-low `rst_n` as noted.
Board cell index = `row*8 + col` (row0 top). Vector bit `i` = cell i.

## Shared encodings
- **grade[2:0]**: 000=F, 001=D, 010=C, 011=B, 100=A. (WIN is a game_ctrl state, not a grade code.)
- **grade start score**: F=0, D=150, C=400, B=750, A=1200. Score 14-bit, saturates 9999.
- **op[1:0]**: 00=AND, 01=OR, 10=XOR, 11=ADD (4-bit add, low nibble compared).
- **shape idx[3:0]**: 0=2x2 square, 1=1x4 horiz, 2=4x1 vert, 3=L, 4=J, 5=T, 6=3x3, 7=1x3, 8=3x1, 9=1x1, 10=1x2, 11=2x1, 12=S, 13=Z, 14=plus, 15=2x3.
- **colour[2:0]**: 000=empty, 001=emerald green, 010=ruby red, 011=cyan/sky, 100=sunset orange, 101=magenta/purple, 110=royal blue, 111=sunny gold.
- **screen[4:0]** (game_ctrl state code): 0=INIT, 1=PLAY, 2=PLACE, 3=CLEAR, 4=BOMB, 5=EXPLODE, 6=QUIZ, 7=HAZARD, 8=LEVEL, 9=REFILL, 10=CHECK, 11=TIMEOUT, 12=MELT, 13=START, 14=GAME_OVER, 15=WIN, 16=ROTATE.
- **FSM codes above are the canonical state encodings.** Video/7-seg/audio only READ.

## clk_gen
- in: `clk_in`, `rst_n`
- out: `clk_out` (25 MHz from 100 MHz via `MMCME2_BASE` + `BUFG` in synthesis; `/4` in sim), `locked` (1 when stable)

## tick_gen #(TICK_CYCLES=25000000)
- in: `clk`, `rst_n`
- out: `tick` (1 clk pulse every TICK_CYCLES clocks)

## input_conditioner #(DEBOUNCE_CYCLES=250000)
- in: `clk`, `rst_n`, `btn[4:0]` ({BTNC, BTNR, BTND, BTNL, BTNU}, raw, active-high)
- out: `pulse[4:0]` (1 clk pulse per clean rising edge)

## sec_timer #(START=20)
- in: `clk`, `rst_n`, `load` (sync load START), `en` (count enable), `tick` (1 s pulse)
- out: `zero` (=1 when value==0), `value[7:0]`

## lfsr16
- in: `clk`, `rst_n`, `advance` (shift when 1), `seed[15:0]`
- out: `q[15:0]` (taps 16,15,13,4 -> 0-index 15,14,12,3)

## shape_rom (combinational)
- in: `idx[3:0]`
- out: `mask[24:0]` (5x5, bit = row*5+col), `color[2:0]`, `width[2:0]` (1..4), `height[2:0]` (1..4)

## board_reg
- in: `clk`, `rst_n`
- in: `place_en`, `place_mask[63:0]`, `place_color[2:0]`
- in: `clear_en`, `clear_mask[63:0]`
- in: `melt_en`, `ice_set_en`, `ice_mask[63:0]`
- in: `explode_en`, `explode_row[2:0]`, `explode_col[2:0]`
- in: `rotate_en` (90 deg clockwise: `new[r][c] = old[7-c][r]`)
- out: `occupied[63:0]`, `color[191:0]` (cell i = color[i*3 +: 3]), `ice[63:0]`

## placement_check (combinational)
- in: `shape_mask[24:0]`, `cursor_col[2:0]`, `cursor_row[2:0]`, `occupied[63:0]`
- out: `placed_mask[63:0]` (in-bounds set bits shifted to board), `fits` (1 iff all set bits in-bounds AND (placed_mask & occupied)==0)

## line_clear (combinational)
- in: `occupied[63:0]`, `ice[63:0]`
- out: `clear_mask[63:0]` (union of cells in full, ice-free rows/cols), `n[4:0]` (0..16), `blocked_by_ice` (1 if any full row/col contains ice)

## score_unit
- in: `clk`, `rst_n`, `floor[13:0]`
- in: `load_en`, `load_val[13:0]`, `add_en`, `add_amt[13:0]`, `sub_en`, `sub_amt[13:0]`
- out: `score[13:0]`
- priority: rst > load > add (cap 9999) > sub (clamp >= floor)

## level_ctrl
- in: `clk`, `rst_n`, `start_load`, `chk_en`, `demote_en`, `start_grade[2:0]`, `score[13:0]`
- out: `grade[2:0]`, `floor[13:0]`, `move_en` (grade>=D), `ice_en` (grade D/B/A), `bomb_en` (grade>=C)
- priority: rst > start_load > demote > chk. Clamps `start_grade` to `<= 4`.

## freeze_ctrl (TDM sequential 64-step scanner)
- in: `clk`, `rst_n`, `trigger`, `occupied[63:0]`, `rand[15:0]`
- out: `ice_mask[63:0]` (3 occupied cells picked via 64-cycle scan), `valid` (1 if 3 found), `done` (1-clk pulse)

## bomb_ctrl
- in: `clk`, `rst_n`, `trigger` (spawn), `finish` (deactivate after explode), `rotate_en` (90 deg CW pos), `occupied[63:0]`, `rand[15:0]`, `move_pulse`, `clear_mask[63:0]`, `clear_valid`
- out: `active`, `pos[5:0]`, `count[3:0]` (8 down to 0), `defused` (combinational), `exploded` (combinational: `active && count==0 && !defused`)

## ps2_hid #(LISTEN_CYCLES=6250000, INHIBIT_CYCLES=2750, RTS_CYCLES=550, REL_SETTLE=25, CMD_TIMEOUT=12500000, ID_WAIT=1500000, BAT_TIMEOUT=37500000, BIT_TIMEOUT=250000, RETRY_CYCLES=25000000)
- in: `clk`, `rst_n`
- inout: `ps2_clk`, `ps2_data` (open-drain; onboard PIC24 USB-HID Boot Mouse/Keyboard bridge)
- out: `dev_mode[1:0]` (0=none, 1=mouse, 2=keyboard), `mouse_active`, `kbd_active`, `rx_activity`
- out (debug): `dbg_mgr_st[3:0]`, `dbg_last_rx[7:0]`, `dbg_rx_cnt[3:0]`, `dbg_lines[1:0]` (`{c_clean, d_clean}`)
- out (mouse): `mouse_x[9:0]` (0..639), `mouse_y[9:0]` (0..479), `btn_left`, `btn_right`, `left_press`, `left_release`, `right_press`
- out (keyboard): `kbd_up`, `kbd_down`, `kbd_left`, `kbd_right`, `kbd_confirm`, `kbd_slot_set`, `kbd_slot_val[1:0]`, `kbd_cycle_slot`, `kbd_quiz_toggle[3:0]`

## quiz_gen #(QUIZ_SEC=15)
- in: `clk`, `rst_n`, `start`, `clear`, `submit`, `tick`, `rand[15:0]`, `ans[3:0]`
- out: `active`, `a[3:0]`, `b[3:0]`, `op[1:0]`, `result[3:0]`, `time_left[6:0]`, `correct`, `wrong`, `timeout`

## vga_sync
- in: `clk` (25 MHz), `rst_n`
- out: `hs`, `vs` (active low), `video_on`, `x[9:0]`, `y[9:0]`

## font_rom (combinational)
- in: `ch[7:0]` (ASCII), `row[3:0]` (0..15)
- out: `bits[7:0]` (1 = lit; MSB = leftmost)

## renderer (2-stage pipelined, BRAM ROMs `ui_text_rom.mem` + `sprite_rom.mem`)
- in: `clk`, `rst_n`, `x[9:0]`, `y[9:0]`, `hs_in`, `vs_in`, `video_on`, `screen[4:0]`, `anim_cnt[5:0]`
- in: `occupied[63:0]`, `color[191:0]`, `ice[63:0]`, `ghost_mask[63:0]`, `ghost_fits`, `ice_blocking`
- in: `bomb_active`, `bomb_pos[5:0]`, `bomb_count[3:0]`
- in: `sel_sw[1:0]`, `slot_used[2:0]`, `cursor_col[2:0]`, `cursor_row[2:0]`
- in: `tray_mask0/1/2[24:0]`, `tray_color0/1/2[2:0]`, `tray_w0/1/2[2:0]`, `tray_h0/1/2[2:0]`
- in: `score[13:0]`, `grade[2:0]`, `move_time[5:0]`, `ice_time[5:0]`, `rot_time[5:0]`
- in: `qa[3:0]`, `qb[3:0]`, `qop[1:0]`, `qans[3:0]`, `quiz_time[6:0]`, `final_grade[2:0]`
- in: `mouse_x[9:0]`, `mouse_y[9:0]`, `mouse_active`, `hid_mode[1:0]`, `hid_dbg_st[3:0]`, `hid_dbg_rx[7:0]`, `hid_dbg_cnt[3:0]`, `hid_dbg_lines[1:0]`, `dragging`, `drag_slot[1:0]`
- in: `pred_clear_mask[63:0]`, `fx_clear_mask[63:0]`, `fx_phase[4:0]`, `cut_mode[1:0]`, `cut_old_grade[2:0]`, `cut_new_grade[2:0]`, `cut_old_score[13:0]`, `cut_new_score[13:0]`
- out: `vga_r[3:0]`, `vga_g[3:0]`, `vga_b[3:0]`, `hs_out`, `vs_out` (all registered & pipeline-aligned)

## bin2bcd (combinational, double dabble)
- in: `bin[13:0]`
- out: `th[3:0]`, `hu[3:0]`, `te[3:0]`, `on[3:0]`

## seg7_driver #(DIV=25000)
- in: `clk`, `rst_n`, `score[13:0]`, `grade[2:0]`, `move_time[5:0]`, `move_en`, `bomb_count[3:0]`, `bomb_active`
- out: `an[7:0]` (active low; AN7 leftmost -> AN0 rightmost), `seg[6:0]` = {CA..CG}, `dp`
- digits: 7-6 move timer (`--` if !move_en), 5 grade letter (F,d,C,b,A), 4 bomb count (blank if inactive), 3-0 score

## audio_sfx
- in: `clk`, `rst_n`, `mute`, `sfx_move`, `sfx_place`, `sfx_clear`, `sfx_defuse`, `sfx_explode`, `sfx_quiz_ok`, `sfx_quiz_bad`, `sfx_promote`, `sfx_win`, `sfx_gameover`, `sfx_bell` (school chime; top.v pulses it when `grade` rises outside START)
- out: `aud_pwm`, `aud_sd`

## game_ctrl #(CLEAR_FX_CYCLES=16, CUTSCENE_CYCLES=24) (main FSM — only writer of game state)
- 19 states (`[4:0]`): 0=INIT .. 15=WIN, 16=ROTATE, 17=CLEAR_FX, 18=CUTSCENE.
- Handles primary mouse drag-and-drop (`mouse_x/y`, `mouse_btn_left`, `mouse_left_press/release`, `mouse_right_press`, `drag_w/h` -> `dragging`, `drag_slot`, `sel_idx`), `demo_jump` override (`SW[15:11]` F..A), quiz mouse submit (`quiz_click_submit`) & abort (`quiz_clear`), plus full `BTNU/D/L/R/C` + `SW[1:0]` support.
- Handles INIT (2-cycle clear), PLAY, PLACE, CLEAR -> CLEAR_FX (`fx_mask`, `fx_phase` flash+dissolve before `clear_en`), BOMB, EXPLODE, QUIZ -> CUTSCENE (mode 2 `ppeem` demotion smash + floor cut), HAZARD, LEVEL -> CUTSCENE (mode 1 `goose` promotion power beam + `+50` bonus), REFILL, CHECK (192-cycle game-over scan + final_grade latch), TIMEOUT, MELT (reload ice_timer), ROTATE (90 deg CW in Grade A every 40s), START, GAME_OVER, WIN.

## top
- in: `CLK100MHZ`, `CPU_RESETN`, `BTNU/D/L/R/C`, `SW[15:0]` (`SW[15:11]`=demo F..A, `SW[10]`=mute, `SW[3:0]`=quiz, `SW[1:0]`=tray backup)
- inout: `PS2_CLK`, `PS2_DATA` (USB-HID mouse via PIC24)
- out: `VGA_R/G/B[3:0]`, `VGA_HS`, `VGA_VS`, `AN[7:0]`, `CA..CG`, `DP`, `LED[15:0]`, `LED16_R`, `LED16_G`, `LED16_B`, `AUD_PWM`, `AUD_SD`
