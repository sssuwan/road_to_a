# DECISIONS.md

Decisions are logged so a fresh agent continues identically. Format: date, question, DECIDED, reason.

## 2026-11-21 — spec Section 16 resolutions (resolved NOW, defaults)
- Q: Ice at grade C (hazard table vs grade table)? DECIDED: hazard rules table wins → ice at D, B, A only (not C). Reason: Section 16 item 1 explicitly says implement per hazard table.
- Q: Ice at grade A? DECIDED: yes (inherited from B). Reason: Section 16 item 2.
- Q: Quiz demotion at lowest bomb grade? DECIDED: demote one grade, never below F (C→D→...→F; at F no further demotion). Reason: Section 16 item 3.
- Q: Move timer at F? DECIDED: none; starts at D (and above). Reason: Section 16 item 4 + hazard table.
- Q: SW[1:0]=11 with BTNC? DECIDED: no block selected; BTNC does nothing (no state change). Reason: Section 16 item 6.
- Q: Move timer timeout floor? DECIDED: −20 but never below current grade's start score. Reason: Section 2.3.
- Q: Score on demotion? DECIDED: reset to demoted grade's start score (F0 D150 C400 B750 A1200). Reason: Section 16 item 7.
- Q: Score saturation? DECIDED: 9999 (14-bit score register). Reason: Section 2.3.
- Q: Hazard-rules table vs grade table priority generally? DECIDED: hazard-rules table (Section 9) beats grade table (Section 2.1). Reason: Section 16 item 1 precedent.

## 2026-11-21 — encodings not fixed by spec (Section 16 item 5)
- Grade code (3-bit): 000=F,001=D,010=C,011=B,100=A. WIN is a game_ctrl state, not a grade code.
- Op code (2-bit): 00=AND, 01=OR, 10=XOR, 11=ADD (4-bit ADD, low 4 bits compared).
- Shape index: 4-bit 0..15. Shape 0=2x2 square, 1=1x4 horizontal, 2=4x1 vertical, 3=L, 4=J, 5=T, 6=3x3 square, 7=1x3, 8=3x1, 9=1x1, 10=1x2, 11=2x1, 12=S, 13=Z, 14=plus, 15=2x3 rectangle. Includes required square/bar/L (Section 16 item 5).
- 3-bit colour palette: 000=empty/black, 001=green(fit ghost), 010=red(no-fit ghost/bomb), 011=light blue(ice), 100=orange, 101=magenta/pink, 110=dark blue, 111=yellow/gold.
- Board cell bit order: index = row*8 + col (row 0 top). Row r = bits [r*8 +: 8], col c = bits {c, c+8, ..., c+56}.
- Tray slot x positions: slot0 x=160, slot1 x=272, slot2 x=384, each 96px wide, 16px gaps, centered at 320 (Section 4.1 suggestion).
- Screen text font: 8x16; generated 5x7 glyphs placed in rows 2..8 of each 8x16 cell (compact, spec says "font 8x16" geometry).

## 2026-11-21 — clocking
- clk_gen.v from LAB10 is NOT present in repo. DECIDED: provide our own synthesizable clk_gen behavioural stand-in (25 MHz /4 counter from 100 MHz, locked=1) guarded by `ifdef SYNTHESIS for an MMCM swap later. Logged as [YOU]: replace with lab MMCM version if required for the board build. Reason: spec says reuse but file absent; keep top synthesizable FLASH-FIRST.
- Simulation uses TICK_CYCLES=10 (tick_gen) and DEBOUNCE_CYCLES small via parameter override.

## 2026-11-21 — start-grade demo
- level_ctrl only promotes by score when game_ctrl asserts chk_en (in LEVEL state). On INIT grade = SW[14:12] and score = floor_of(start_grade) (NOT 0). Reason: with score 0 the first LEVEL check would demote a demo-started grade back to F; loading the start grade's floor keeps the demo grade stable. Slight deviation from 'clear score', necessary for the demo switch to work.

## 2026-11-21 — tooling
- iverilog/vvp not installed by brew; built from source (steveicarus/iverilog) with brew bison/flex in PATH, prefix $HOME/.local/iverilog. scripts/run_tests.sh uses that absolute path. Verified iverilog 14.0 compiles+runs a smoke test THIS session.
- vivado NOT on PATH; builds/board flashing NOT VERIFIED here. Milestones still tagged; [FLASH] gives commands.

## 2026-11-21 — Vivado synthesis fixes (verified THIS session)
- Q: Synthesis failed in bomb_ctrl? DECIDED: replaced loop-variable early-exit (`k = 64`) with a `found` flag; Vivado now converges. Reason: Synth 8-3380 loop condition does not converge.
- Q: DRC multiple-driver on move_zero/ice_zero? DECIDED: removed continuous assignments in top and use sec_timer `.zero` outputs directly. Reason: MDRV-1.
- Q: Vivado availability? DECIDED: use /Users/preaw/Documents/Preaw_Project-NT/vivado.sh (Docker vivado-base:2024.2, workspace mounted at /workspace). Reason: vivado not on PATH.
- Build result: 0 errors, 0 critical warnings, WNS=8.341ns, build/top.bit generated. Flash: openFPGALoader -b nexys_a7_100 build/top.bit -> Load SRAM 100%, done 1 (SRAM volatile).

## 2026-11-21 — UI pass + placement bug fixes (verified THIS session)
- Q: Why could a tray block be placed twice? DECIDED: gate PLAY placement with `!sel_used` (`slot_used[sel_sw]`) and hide the ghost for used/none-selected slots. A used slot now renders gray and loses its "(SEL)" label. Reason: the FSM never checked the selected slot before PLACE, so the same shape could fill the board and reach GAME_OVER quickly (the reported "gray freeze").
- Q: Why was most in-play text missing? DECIDED: the play layout is drawn for every state except QUIZ(6), GAME_OVER(14), WIN(15), not just INIT. Reason: text_layer keyed everything on `screen==0`, so the status/legend/tray text vanished during actual play.
- Q: Why were tray/legend labels invisible? DECIDED: font_rom only has upper-case glyphs; all UI strings are now upper-case. Reason: prior lowercase literals rendered as blanks.
- Q: GAME_OVER was a full gray screen? DECIDED: replace with a bordered panel ("GAME OVER", grade, score, "PRESS BTNC TO START"). Reason: full `12'h888` read as a freeze.
- Interface change (frozen file updated first): text_layer gains `sel_sw[1:0]`, `slot_used[2:0]` inputs for the live "(SEL)" tray label. tb_text_layer + docs/INTERFACES.md updated; suite green.
- Quiz question/answer now shown in 4-bit binary (matches brief image), not hex.
- UI generator: scripts/gen_text_layer.py regenerates rtl/text_layer.v (80x30 grid).
- Verification: 23/23 tbs PASS; Vivado build 0 errors / 0 warnings, WNS=8.341ns, build/top.bit regenerated. Flashed this session via openFPGALoader (Load SRAM 100%, done 1); on-monitor look NOT VERIFIED by the agent.

## 2026-11-21 — START screen, hardware reset, clear-on-restart (requested by user)
- Q: After GAME OVER/WIN, should BTNC restart directly or show a start screen? DECIDED (user picked): GAME OVER/WIN + BTNC -> START(13); START + BTNC -> INIT -> PLAY. Reason: requested start/menu screen; gives the player a clean re-entry and a place to show controls.
- Q: How to clear the board on restart? Root cause: `gc_clear_mask_out` is registered, so on the cycle `state==INIT` the top mux selected the registered (stale) `line_mask` instead of all-ones. DECIDED: keep S_INIT for 2 cycles via internal `init_done` (first cycle sets clear_en/mask all-ones, second cycle lets board_reg consume it, then proceed). No new state, no extra interface. Reason: minimal, synchronous, tb-verified; `init_done` is FSM-internal.
- Q: Why did the demo grade/score not relatch on restart? `level_ctrl` only promoted/demoted; nothing loaded a new start grade. DECIDED: add `level_ctrl.start_load` (priority rst > start_load > demote > chk), driven by a new `game_ctrl.start_load` output asserted in START; loads `start_grade` and its floor. Reason: makes SW[14:12] effective on every restart; interface change logged here and in docs/INTERFACES.md.
- Q: Repurpose state 13? DECIDED: 13 = START (was ROTATE, never implemented; no user-visible rotate feature). Reason: no spare state needed; 4-bit code space is full and ROTATE was dead.
- Q: On-board reset? DECIDED: wire `CPU_RESETN` (Nexys A7 pin C12, LVCMOS33, active low) and use `rst_n = CPU_RESETN & ~SW[15]`. Reason: user asked for the physical reset button; SW[15] kept as an alternate (active high).
- Q: How to get the mockup-level big headings on 640x480? DECIDED: add generated `head_text` ROM (40x15 grid, 16x32 cells = 2x font) and overlay it in the renderer at y=12; small text stays in `text_layer`. Reason: mockups use large titles ("ROAD TO A", "GAME OVER") that the 8x16 grid cannot reproduce; generated source is hand-maintainable via scripts/gen_head_text.py.
- Renderer overhaul: rounded panels + drop shadows (`corner_cut`), muted palette, board bevel/grid, cursor frame, bomb ring/core, ghost outline, tray slots, professor figure, legend icons, quiz header + timer bar, GAME OVER/WIN panels. Bug found by offscreen rendering: `corner_cut` squared a 4-bit value in 8-bit arithmetic, so 12^2+12^2 wrapped to 32 and corners were never cut; fixed with 10-bit intermediates.
- Win confetti: the tiled XOR/sum patterns were too busy in the PNG check; replaced with six fixed diamond sparkles (3 gold, 3 pink) outside the win panel.
- Quiz headline: "BOMB EXPLODED - LOGIC QUIZ" overflowed the box; shortened to "BOMB EXPLODED - QUIZ" at big cell 10 (fits with margin).
- START instructions now include "F > D > C > B > A" and "CPU RESET = FULL RESTART"; start panel extended to y=420 to fit.
- Verification THIS session: 24/24 tbs PASS (new tb_head_text); offscreen raw framebuffer dumps of START/PLAY/QUIZ/OVER/WIN converted to PNG and visually inspected. Vivado build: 0 errors, 0 critical warnings, WNS=8.316ns; flashed SRAM via openFPGALoader -b nexys_a7_100 (Load 100%, done 1). On-monitor look NOT VERIFIED by the agent.

## 2026-11-21 — release tag
- User asked to save the repo as "vv1.0.0". DECIDED: create annotated `v1.0.0` as the canonical release tag and a lightweight `vv1.0.0` alias on the same commit (covers the literal request and standard semver).
- User then asked to publish to GitHub for other agents. DECIDED: private repo `newton1306/road-to-a-vivado`, branch `main`, tags `v1.0.0`/`vv1.0.0` + `flash-m*`, and a GitHub Release `v1.0.0`. Reason: private by default (no public exposure without asking); name matches the project without spaces/parens; agent context files (AGENTS.md, CLAUDE.md, GEMINI.md, .cursor, .github) are already tracked so other agents can continue.
- Repo hygiene for the published release: stop tracking Vivado-generated `.Xil/top_propImpl.xdc` and `clockInfo.txt` (now gitignored); README refreshed to the current 24-tb / START / CPU-reset / WNS=8.316ns state.


## 2026-11-21 — Windows Vivado 2024.2 full revision, Block Blast visual overhaul, bug fixes, and stretch goals
- **Critical hardware bugs fixed:**
  - `game_ctrl.v` 1-cycle stale-read race: `place_en`, `clear_en`, `melt_en`, `explode_en`, `rotate_en`, `lvl_demote_en` were registered outputs consumed by the very next state before `board_reg`/`level_ctrl` latched them (so line clear awarded 0 pts and missed defuse). Fixed with explicit 2-cycle `sub` handshakes across `INIT/PLACE/CLEAR/EXPLODE/QUIZ/HAZARD/LEVEL/MELT/ROTATE`.
  - `bomb_ctrl.v`: `exp_r` pulsed during `S_CLEAR` and cleared before `S_BOMB`, so bombs never exploded in hardware; and `move_pulse` fired before `line_clear`, breaking last-move defuse. Made `exploded` combinational (`active && count==0 && !defused`) until `finish`, and added `found` full-board guard + `rotate_en` CW position update.
  - `game_ctrl.v` `S_MELT` infinite loop: `ice_en` ran even with `|ice==0` and `S_MELT` never reloaded `ice_timer`. Fixed: `ice_en` only active when `has_ice`, `S_MELT` reloads `ice_load` and transitions after `melt_en` commits.
  - `game_ctrl.v` `final_grade` on `GAME_OVER`: latched `final_grade <= grade` when `check_cnt >= 192` (previously stuck on `start_grade`).
  - `quiz_gen.v`: fixed off-by-one timeout (`time_left <= 7'd1` for full 15s).
  - `seg7_driver.v` + `top.v`: fixed reversed `AN[7:0]` digit order (AN7..6 move timer, AN5 grade, AN4 bomb, AN3..0 score) and raised `DIV` from `16` (1.56 MHz ghosting) to `25000` (1 kHz clean scan).
  - `clk_gen.v` + `top.v`: replaced `/4` divider in synthesis with real `MMCME2_BASE` + `BUFG` kept locked across resets; 3-FF reset sync on `clk25`; 2-FF sync on `SW[15:0]`; free-running `lfsr16` during `START`/`PLAY`.
  - `input_conditioner.v`: replaced immediate edge flip with true `DEBOUNCE_CYCLES` stability counter.
  - `level_ctrl.v`: clamped `start_grade <= 4` and reset `grade` to constant `3'd0` on async `!rst_n` (eliminated 3 `LDC` latches; `START` state synchronously loads `safe_start`).
  - `freeze_ctrl.v`: converted 64-step unrolled combinational adder loop (which caused 272 logic levels / `-126.4 ns` WNS) into a 64-clock TDM sequential micro-FSM (`done` handshake).
- **Block Blast visual overhaul & BRAM pipeline:**
  - Replaced `text_layer.v`/`head_text.v` giant combinational muxes with `scripts/gen_assets.py` -> `rtl/ui_text_rom.mem` + `rtl/sprite_rom.mem` (BRAM-inferred) + upgraded bold `6x11` `rtl/font_rom.v` + 2-stage pipelined `rtl/renderer.v` (`vga_r/g/b, hs_out, vs_out`).
  - Added 3D beveled jewel tiles, centered tray shapes (`shape_rom` `width`/`height`), frosted ice overlay preserving block colors, bomb sprite with centered countdown digit, visual `SW[3:0]` quiz switches, `ICE HOLDS LINE!` / `ROTATE IN Xs!` alerts, Professor + Trophy WIN screen, and decorative START blocks.
- **Stretch goals implemented:** Grade A 90-degree CW board/ice/bomb rotation every 40s (`S_ROTATE`, 3s warning), `LED16_R` bomb warning (`<= 2` moves), and `audio_sfx.v` PWM mono SFX (`AUD_PWM`/`AUD_SD`, mute on `SW[11]`).
- **Tooling note:** Parentheses in workspace folder `(GAME) Road to A` break Xilinx `.bat` wrappers when `PWD` matches it, so `scripts/run_xsim_tests.ps1` runs from `D:\vivado_tmp\road_sim` with `TEMP/TMP` on `D:\vivado_tmp`.

## 2026-11-21 — Primary USB Mouse Drag-and-Drop, CPU-only Reset, and SW[15:11] Demo Cheats
- **USB Mouse Control (`ps2_mouse.v` on `PS2_CLK` F4 / `PS2_DATA` B2):**
  - Implemented open-drain `0xF4` Enable Data Reporting host init + BAT auto-retry + 3-byte packet parser (9-bit PS/2 sign extension `{pkt_b0[4], pkt_b1}` and `{pkt_b0[5], rx_byte}`), clamped to `640x480`.
  - Primary tray-to-board drag-and-drop: pressing left button on a tray slot lifts it (`dragging=1`, `drag_slot`, `sel_idx` auto-selected), renders a floating full-size `32x32` Block Blast shape centered under a `12x16` arrow cursor while snapping the live green/red ghost preview on the 8x8 board, and places cleanly on left release (`drop_pending` waits 1 clk for combinational `placement_check`). Physical `BTNU/D/L/R/C` + `SW[1:0]` remain functional (flipping `SW[1:0]` takes `eff_sel`).
  - Also enabled mouse clicks for `START` / `GAME OVER` / `WIN`, clicking `QUIZ` visual switches (`quiz_mouse_xor ^ SW[3:0]`), and clicking the `QUIZ` submit button pill (or right-clicking to submit/cancel drag/cycle unused slot).
- **Reset & Switch Reassignment:**
  - Removed `SW[15]` reset (`CPU_RESETN` on pin `C12` is now the sole hardware reset).
  - Mapped `SW[15:11]` as Demo Cheat switches (`SW[15]=F`, `SW[14]=D`, `SW[13]=C`, `SW[12]=B`, `SW[11]=A`): selects starting grade on `START` and triggers an immediate `demo_jump` (via rising-edge priority + `quiz_clear`) to that stage from any active screen (`PLAY`/`QUIZ`/`GAME OVER`/`WIN`).
  - Moved PWM audio mute from `SW[11]` to **`SW[10]`**.

## 2026-11-21 — Unified USB Mouse + Keyboard HID Fix (`ps2_hid.v`)
- **Root cause of unresponsive mouse (`mouse_active == 0` on Nexys A7):**
  1. `ps2_mouse.v` held Request-to-Send (`PS2_DATA=0`) for only `4 us` (vs Digilent `Ps2Interface.vhd` `20 us`), used only `10 ms` TX ACK timeout (too short for PIC24 USB-HID polling/BAT), skipped `0xFF` Reset / `0xF2` Read ID, didn't wait for full rising edge after CLK release/ACK, and hid `mouse_active` until movement packets arrived.
- **Fix (`rtl/ps2_hid.v` wired to `CPU_RESETN` `rst_n`):**
  - Implemented Digilent-aligned 11-clock open-drain TX handshake (`22 us` RTS, rising/falling clock synchronization, `500 ms` ACK/BAT window, `250 ms` passive listen on boot), `0xFF` -> `0xF2` -> `0xF4` auto-detection distinguishing Mouse (`0x00`/`0x03`/`0x04`) vs Keyboard (`0xAB`/`0x83`/scan-code breaks), plus hot-plug `0xAA` recovery.
  - Added full PS/2 Set-2 Keyboard controls as fallback (`WASD` / Arrow keys = move, `1`/`2`/`3` or `Q`/`E`/`Tab` = tray slot, `Space`/`Enter` = place/confirm/submit, `Z/X/C/V` = toggle Quiz bits `SW3..SW0`).
  - Added visible VGA status (`USB J5: MOUSE OK!` / `KEYBD OK!` / `WAIT...` on START and `J5: ...` on PLAY) plus `LD16` diagnostics (`LED16_G` solid=Mouse / blink=Keyboard, `LED16_B` 50 ms flash on PS/2 RX byte).
  - Saved git branch/tag `backup-m9` at commit `e726e38` before applying these changes.

## 2026-11-21 — Block Blast Clear/Predict FX, Goose/PPeem Cutscenes & Legend Accuracy (`flash-m11`)
- **Anticipated Clear Glow (`top.v` `u_pred_lc` -> `renderer.v` `pred_clear_mask`):**
  - Instantiated a second combinational `line_clear` on `occupied | (ghost_fits ? ghost_mask : 64'd0)` so any valid placement hovering over rows/columns that would clear immediately highlights those completing lines and the board frame in animated Block-Blast neon aurora (`5ff`/`fe4`/`f6e`/`6fb`) + white sparkles.
- **Clear Flash & Dissolve (`game_ctrl` `S_CLEAR_FX = 5'd17`, `CLEAR_FX_CYCLES = 11_000_000` / 0.44 s):**
  - Latches `fx_mask <= clear_mask`, adds points immediately, plays `fx_phase = 0..15` bright white/gold/cyan flash followed by `fx_phase = 16..31` inward square shrink (`15 -> 0`) with diagonal burst particles before pulsing `clear_en <= 1` (`bomb_ctrl` still sees `n_clear != 0` cleanly). Sim override `CLEAR_FX_CYCLES = 32` keeps all unit/integration TBs fast.
- **Goose & PPeem Pixel-Art Cutscenes (`scripts/gen_assets.py`, `S_CUTSCENE = 5'd18`, `CUTSCENE_CYCLES = 55_000_000` / 2.2 s):**
  - Expanded `sprite_rom.mem` to `16384 x 5b` BRAM (`3` RAMB36 blocks) holding `goose32` (exact `23x23` sprite from `image_source/goose.jpg`), `ppeem64` (`64x64` floodfilled-cutout pixel portrait from `image_source/ppeem.jpg`), and `club32` (`32x32` wooden club).
  - Both mascots idle cleanly in bottom-left (`goose`) and bottom-right (`ppeem`) of `PLAY` without overlapping the tray or `J5:` label. Grade Promotion launches `cut_mode = 1` (`goose` flies to center with golden aura/energy beam + `+50` power bonus applied at mid-cutscene `fx_phase = 16`); Quiz Demotion launches `cut_mode = 2` (`ppeem` flies to center swinging `club32` down with impact starburst onto center score pill while resetting score to `floor_of(grade - 1)`).
- **Legend Fix:**
  - Updated right-side `LEGEND` `ICE CELL`, `GREEN GHOST`, and `RED GHOST` icons to match the real board visuals (frosted cyan overlay with `9ef` border & `cff` frost cracks; low-opacity checkerboard dithered ghost outlines `4f9/3a6` and `f45/a23` over navy wells).

## 2026-12-04 — PS/2 HID Mouse Reliability Hardening & Live `J5:` Wire Telemetry
- **Diff check (`v3.0.0` vs `v3.0.1`):** Confirmed zero changes to `ps2_hid.v`, `PS2_CLK/DATA` pins, or cursor logic between working `v3.0.0` and `v3.0.1`.
- **Root-cause hardenings in `rtl/ps2_hid.v`:**
  - Eliminated false `DEV_KBD` misclassification on `0xF2` Read ID timeout (kept `DEV_NONE` so mice never get permanently locked out of cursor/movement parsing).
  - Widened `BAT_TIMEOUT` to `1.5 s` (`37,500,000` cycles), tightened debounce to `4` cycles (`160 ns`) matching Digilent's `150 ns`, triggered RX unconditionally on `clk_fall`, waited for `(c_clean && d_clean)` bus idle after TX ACK, added alternating `0xFF`-skip (`0xF2 -> 0xF4`) recovery for mice that hang on `0xFF`, and ensured 1st passive 3-byte mouse packet promotes `DEV_MOUSE` and moves immediately without getting interrupted by `RETRY_CYCLES` mid-packet.
  - Exported `dbg_mgr_st`, `dbg_last_rx`, `dbg_rx_cnt`, `dbg_lines` to `renderer.v` (`J5: Ws:XX CDn`) so USB-HID / PIC24 link state is directly visible on VGA whenever `hid_mode == 0`.

## 2026-12-06 — Helpers, grade info cards, Ice 2, SW7 auto play (branch `feature/helpers-autoplay`)
- Q: How many helpers and how are they earned? DECIDED: start each game with 1 SHUFFLE + 1 HAMMER, max 3 each; 2+ lines in one move = +1 SHUFFLE, bomb defuse = +1 HAMMER. Reason: group's handwritten feature list.
- Q: Can helpers be used anytime or only at GAME OVER? DECIDED: anytime in PLAY, and a new S_STUCK prompt replaces GAME OVER while any helper is left. Reason: keeps the game recoverable; GAME OVER still happens with 0 helpers or on "give up".
- Q: SHUFFLE dealing? DECIDED: per unused slot, start from a random shape (never the current one) and step through the 16 shapes until placement_check finds a fit (max 16x64 checks per slot, about 1k cycles); used slots untouched. Reason: guarantees a playable block without a new search module (reuses u_pc).
- Q: HAMMER limits? DECIDED: only occupied, non-bomb cells; cancel keeps the helper. Cell removal uses board_reg clear with clear_force=1 (no line scoring). Reason: bomb must stay a threat; hammer is "break 1 block".
- Q: Ice 2 placement? DECIDED: grade B and A only; the lowest-index cell of the 3 frozen cells becomes Ice 2 (not in `ice`, so it doesn't block lines), cracked by a line clear, removed by the next one; melt_en does not touch it. Reason: "ice that needs 2 clears" without changing line_clear.
- Q: Info card timing? DECIDED: new S_INFO (19) after every promotion cutscene and after INIT when start grade > F; waits for click/Space/BTNC; timers are paused because they only run in S_PLAY. Text lives in ui_text_rom 12288.. (4 cards x 16 rows x 64), no BRAM size change.
- Q: Auto play? DECIDED: SW7, AUTO_CYCLES = 12.5M (0.5 s) per step; S_AUTO scans all 192 placements reusing placement_check + u_pred_lc and picks most lines > bomb line > biggest block > lowest row; quiz answer = quiz_gen result; START/INFO/GAME OVER/WIN/STUCK continue after 4 steps. Reason: demo runs hands-free with the same hardware paths as a player.
- Q: Hammer cursor with no mouse? DECIDED: follows the mouse only when the mouse moves to another cell, so BTN/arrows work when the idle cursor sits over the board.

## 2026-12-06 — Exam-paper UI theme (branch `feature/exam-theme`)
- Q: What look? DECIDED: "exam booklet / report card": papers on a wooden desk, blue-black ink text, red pen for warnings and teacher comments, blocks drawn as sticky notes (flat color, outline, folded corner), the board as graph paper. Reason: the group wanted a UI different from the dark navy arcade look, and the theme matches the grade-climbing story.
- Q: Layout? DECIDED: every hit box and position stays the same (board 192..447 x 64..319, tray slots, quiz CTA, helper buttons, sprites, text rows), so game_ctrl/top are untouched. Only renderer.v colors/shapes, three strings in renderer.v and a few text rows in gen_assets.py changed.
- Q: Panel names? DECIDED: STATUS -> REPORT CARD, LEGEND -> CHEAT SHEET (same content). GAME OVER adds "SEE ME AFTER CLASS!", WIN adds "EXCELLENT WORK!" and the A is circled in red. One-line revert each in `scripts/gen_assets.py` if the group prefers the old names.
- Q: Visual states kept? DECIDED: ghost = dashed pencil outline + light dither (green fits / red cannot fit); line about to clear = highlighter colors cycling (yellow/green/pink/orange); clear FX = highlight flash + red-pen strike, then the note shrinks; ice = 2 px blue frame + white line + frost dither (note under it stays visible); Ice 2 = thick double frame + cross; hammer = red X; keyboard cursor = dark ink brackets; board frame flashes as before (clear, prediction, rotation warning).
- Q: New UX? DECIDED: (1) score slip "+40 GREAT!" over the board during S_CLEAR_FX: renderer latches `score` while state != 17, shows score - latched, word from the number of full rows+cols in `fx_clear_mask` (1 GOOD, 2 GREAT, 3 SUPER, 4+ PERFECT); (2) move bar and its number blink red/orange at <= 5 s; (3) current grade box and YOU label in red, passed grades green. Bomb sprite is hidden under the slip.
- Q: Block colors? DECIDED: 7 pastel sticky-note colors (lime 8d5, coral f67, cyan 5ce, orange f93, purple b7e, blue 68f, yellow fd4) with matching light/dark shades; tb_renderer pixel checks updated to the new colors.
- Q: Wooden desk? DECIDED (later the same day): replaced by a modern study desk, flat blue-grey mat (8ab) with a faint dot grid, white paper, cooler shadows (678). Reason: the brown wood looked old.
- Q: Extra decorations? DECIDED: all drawn by renderer.v from x1/y1 (no new ROM): pencil + ruler + eraser on the desk, paper clip on the REPORT CARD, binder clip on the CHEAT SHEET, washi tape on the board corners and the info card, red check marks on passed grades, PASSED stamp during a promotion, move timer as a pencil that gets shorter, ice timer as a melting ice cube.
- Q: Student on the grade road? DECIDED: replaces the "YOU" text. Target x = grade box centre + progress to the next grade (F 0-150, D 150-400, C 400-750, B 750-1200, A 1200-2000, 0..39 px), computed in a 3-stage registered pipeline (one 10x9 multiply) so it does not sit on the pixel path; walks 1 px every 2 frames; snaps back to F on START.
- Q: Frame-based effects? DECIDED: one `frame_tk` (x = 0, y = 480, in vertical blank) drives the walker, the note slap (diff of `occupied` once per frame, 12 frames), the GAME OVER grading timer and the page slides. Effects arm after the first frame, so testbenches that never reach y = 480 see the old static picture.
- Q: Page slides? DECIDED: only START -> PLAY (cover slides up), PLAY -> QUIZ (sheet slides in) and QUIZ -> PLAY (sheet slides down), detected from the screen group. Stage 0 uses an effective y (`ye`) and an effective screen code (`scr_e`) per pixel, so the moving page is the real screen drawn at a shifted y; the mouse cursor uses the real y. Other screen changes stay instant.
- Q: Best score? DECIDED: kept in renderer.v (display-only register, latched when GAME OVER / WIN appears), lost on CPU reset or power off. Reason: no new ports between modules; game_ctrl is untouched.
- Q: Sounds? DECIDED: school chime (E5-C5-D5-G4 with a bell-like fade) when the grade goes up during a game; top.v makes `sfx_bell` from a rising `grade` (not on START, so picking the start grade with SW15-11 is silent). Place = two pencil strokes (LFSR noise) instead of the C4->F4 pop. Other sounds unchanged.
- Q: Student too small? DECIDED (polish): drawn 2x (18x24) at y 34..57, in front of the header strip and under the grade boxes, with a 1 px shadow at y 58, so it never covers a grade letter; grade A progress is capped at 23 px so it stops before the professor sprite.
- Q: Which screens slide? DECIDED (polish): START -> PLAY (cover up), PLAY -> QUIZ / GAME OVER / WIN (sheet in), QUIZ -> PLAY (sheet down). The GAME OVER grading timer starts after the slide, so slide + grading (about 1.8 s) still fits before SW7 auto play leaves GAME OVER.
- Q: BOMB or ALARM? DECIDED (polish): the word stays "bomb" everywhere (proposal, REPORT CARD, rules cards); the CHEAT SHEET says "TIME BOMB / 0 = POP QUIZ!" so the alarm-clock picture fits the word.
- Q: Bomb look? DECIDED: drawn as a "POP QUIZ" alarm clock because at 0 it opens the logic quiz; rules, the BOMB label on the REPORT CARD and the 7-seg digit stay the same. sprite 0x0640 replaced in gen_assets.py (rest of sprite_rom.mem unchanged), the QUIZ screen blast icons now use the same clock.
- Q: SHUF / HAMR buttons cramped? DECIDED (polish): buttons at y 289..312 (5 px of paper above and below, so they no longer touch the GOAL / status line) and x 24..91 / 96..163 (same margin both sides); their labels are drawn 2 px right / 5 px down from the 8x16 text grid so both are centred (HAMR was 4 px left of centre). The label geometry is registered one pixel early, so the font lookup only gets a 2:1 mux. game_ctrl.v hit boxes moved with the buttons.
