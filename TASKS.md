# TASKS.md

FLASH-FIRST order. Status: [ ] todo, [~] in progress/blocked, [x] done+PASS.

## M0-M5 + Post-M5 + Full Windows Revision (ALL COMPLETE)
- [x] `clk_gen` — real `MMCME2_BASE` + `BUFG` in synthesis (keeps VGA locked on reset), `/4` in sim (`tb_clk_gen.v` PASS)
- [x] `tick_gen` — 1 Hz tick (`TICK_CYCLES=25000000` board / `10` sim, `tb_tick_gen.v` PASS)
- [x] `input_conditioner` — glitch-proof stability debouncer + 2-FF sync (`tb_input_conditioner.v` PASS)
- [x] `vga_sync` — 640x480@60Hz timing (`tb_vga_sync.v` PASS)
- [x] `board_reg`, `shape_rom`, `placement_check`, `line_clear` — 3D color palette, bounding box centering, `blocked_by_ice`, `rotate_en` (`PASS`)
- [x] `level_ctrl`, `score_unit`, `sec_timer`, `lfsr16` — 0 latches, clamped `start_grade`, free-running LFSR during play (`PASS`)
- [x] `freeze_ctrl` — TDM 64-step sequential scanner (`0` latch, `WNS > 0`, `tb_freeze_ctrl.v` PASS)
- [x] `quiz_gen` — added synchronous `clear` input (`quiz_clear`) for clean demo-jump abort (`tb_quiz_gen.v` PASS)
- [x] `ps2_hid` — unified PS/2 Boot-HID Mouse + Keyboard host (`PS2_CLK` F4, `PS2_DATA` B2, `0xFF`/`0xF2`/`0xF4` auto-detect, hot-plug, 2-FF + stability filter, `tb_ps2_hid.v` PASS)
- [x] `game_ctrl` — 19-state FSM (`S_CLEAR_FX=17`, `S_CUTSCENE=18` with `CLEAR_FX_CYCLES`/`CUTSCENE_CYCLES`), primary mouse tray drag-and-drop, keyboard slot (`1-3`/`Q/E/Tab`) + cursor/confirm (`WASD`/Arrows/`Space`/`Enter`), click-to-start/submit/continue, live `eff_sel`, `demo_jump` stage override, 2-cycle handshakes, `S_ROTATE` (`tb_game_ctrl.v` PASS)
- [x] `renderer` + `font_rom` + BRAM `.mem` assets (`scripts/gen_assets.py`) — 2-stage pipelined Block Blast 3D graphics, anticipated line-clear neon aura (`pred_clear_mask`), flash+dissolve `S_CLEAR_FX`, `goose32` & `ppeem64` & `club32` (`image_source/`), idle corner mascots + Promotion/Demotion cutscenes, board-accurate `ICE CELL`/`GREEN GHOST`/`RED GHOST` Legend icons, floating dragged `32x32` block + `12x16` arrow cursor (`tb_renderer.v` PASS + PNG visual audit)
- [x] `bin2bcd`, `seg7_driver` — fixed `AN[7:0]` digit order + `DIV=25000` (`PASS`)
- [x] `audio_sfx` — PWM mono sound effects + `SW[10]` mute (`tb_audio_sfx.v` PASS)
- [x] `top`, `constraints/nexys_a7.xdc`, `scripts/synth_checkpoint.tcl`, `scripts/impl_only.tcl`, `scripts/program.tcl` — `CPU_RESETN`-only reset, `SW[15:11]` Demo Cheats F..A, `PS2_CLK/DATA` pullups (`tb_top.v` & `tb_game_full.v` PASS)

## 2026-12-06 — Helpers / info cards / Ice 2 / auto play (branch `feature/helpers-autoplay`)
- [x] `board_reg` — `ice2` + `clear_force` (crack vs remove), rotate/explode/melt rules (`tb_ice2.v` PASS)
- [x] `ps2_hid` — `R`/`H` keys -> `kbd_shuffle`/`kbd_hammer` (held key counts once, `tb_ps2_hid.v` PASS)
- [x] `game_ctrl` — S_INFO 19, S_SHUF 20, S_HAMMER 21, S_SMASH 22, S_STUCK 23, S_AUTO 24, helper counters + earn rules, SW7 auto play (`tb_helpers.v` PASS, `tb_game_ctrl`/`tb_game_full`/`tb_top` updated, PASS)
- [x] `renderer` + `gen_assets.py` — SHUF/HAMR buttons, hammer target, Ice 2 frame, stuck box, 4 grade info cards, START help lines (Icarus + Verilator sim screenshots checked)
- [ ] Vivado build: check 0 latches, WNS >= 0 (new S_AUTO path: placement_check -> u_pred_lc -> compare), BRAM count unchanged — NOT VERIFIED
- [ ] Board test: SW7/SW8/SW9 (SW8/SW9 are LVCMOS18 pins, already in XDC), R/H on USB keyboard, info cards, auto play — NOT VERIFIED

## 2026-12-06 — Exam-paper UI theme (branch `feature/exam-theme`)
- [x] `renderer` restyle: desk + paper panels, sticky-note blocks, graph-paper board, index-card tray, cover-sheet START, pop-quiz QUIZ, report-card GAME OVER, certificate WIN, memo info cards, paper cutscene card (`tb_renderer.v` PASS with new colors)
- [x] Line-clear score slip (`+NN WORD`) + move bar red blink at <= 5 s
- [x] `gen_assets.py`: REPORT CARD / CHEAT SHEET titles, teacher comments on GAME OVER / WIN (sprite_rom.mem unchanged)
- [x] Modern desk colors (blue-grey dotted desk mat, white paper) + desk props: pencil, ruler, eraser, paper / binder clips, washi tape, red check marks, PASSED stamp, pencil move timer, melting ice cube
- [x] Student walks along the F > D > C > B > A road (replaces "YOU"), Goose hops on line clears, PPeem shakes when the bomb or move timer is about to run out, 4 star stickers on the REPORT CARD, GAME OVER teacher comment by final grade
- [x] Newly placed notes pop in and bounce; GAME OVER grading animation (lines written in, red circle drawn, GRADED stamp); START cover slides up, QUIZ sheet slides in / out
- [x] Best score since power-on on the START cover, NEW / RECORD! stamp on GAME OVER, "* NEW RECORD! *" on WIN
- [x] `audio_sfx`: school chime on grade up (`sfx_bell` from top.v), pencil scratch on place (`tb_audio_sfx` extended, PASS)
- [x] Bomb sprite -> "POP QUIZ" alarm clock (shakes at <= 2), alarm clocks on the QUIZ screen, CHEAT SHEET "ALARM BOMB / 0 = POP QUIZ!"
- [x] Verilator simulator run through START -> PLAY -> info card -> auto play -> quiz -> STUCK -> GAME OVER grading -> START with BEST (`shots_all.txt`, `shots_over.txt` in the simulator folder)
- [x] Polish: student drawn 2x, GAME OVER / WIN slide in, CHEAT SHEET "TIME BOMB" (26/26 tb PASS)
- [ ] Vivado 2-phase build: check WNS >= 0, LUTs, 0 latches, BRAM count; look at the colors on the real VGA monitor; listen to the new sounds

