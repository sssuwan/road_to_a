# Road to A — Nexys A7-100T (VGA 640x480@60Hz)

Single-player 8x8 Block-Blast-style grade-climbing puzzle in Verilog-2001 targeting Digilent Nexys A7-100T (`xc7a100tcsg324-1`).

## Features
- **Grade Progression (F -> D -> C -> B -> A -> WIN at 2000 pts):** Journey bar to the Professor on VGA + `LED[4:0]`.
- **Exam-paper theme (branch `feature/exam-theme`):** papers on a modern blue-grey desk with pencil, ruler, eraser, clips and washi tape; ink text, red-pen marks, sticky-note blocks on a graph-paper board, report card / cheat sheet panels, "+40 GREAT!" score slip on line clears. A student walks along the grade road, Goose and PPeem react, star stickers collect on the report card, new notes pop in, GAME OVER is graded by the teacher (comment by grade, red circle, stamp), START / QUIZ pages slide, best score + NEW RECORD! stamp, school chime on grade up, pencil-scratch place sound, and the bomb is a "POP QUIZ" alarm clock. Same layout, rules and controls as before.
- **Block Blast 3D Graphics (original look, `main`):** 2-stage pipelined VGA renderer backed by BRAM ROMs (`rtl/ui_text_rom.mem`, `rtl/sprite_rom.mem`), bold `6x11` font (`rtl/font_rom.v`), 3D beveled jewel tiles, centered tray shapes, icy crystal overlays, bomb sprite with live countdown digit, visual `SW[3:0]` quiz switches, and Professor + Trophy WIN screen.
- **Hazards & Stretch Goals:**
  - Grade D/B/A: 20s move timer (`-20` timeout penalty, clamped to grade floor) + 40s Freeze (3 random cells via TDM 64-step `freeze_ctrl`, melting re-runs line clear).
  - Grade C/B/A: Bomb (8-move countdown; clear line to defuse `+50`; explode at 0 clears row/col and opens 15s Logic Quiz for `+30` or grade demotion).
  - Grade A stretch: 90-degree clockwise board + bomb rotation every 40s (3s visual warning), `LED16_R` bomb warning (`<= 2` moves), and PWM mono audio SFX (`AUD_PWM` / `AUD_SD`, mute via `SW[10]`).
- **USB Mouse (Primary) & USB Keyboard (Fallback) on Port J5:** Plug a Boot-HID USB mouse (`PS2_CLK`/`PS2_DATA`) to drag blocks directly from the tray onto the 8x8 board, or plug a USB keyboard (`WASD`/Arrows move, `1/2/3`/`Q/E/Tab` select tray, `Space`/`Enter` confirm/place/submit, `Z/X/C/V` toggle Quiz bits). `SW[15:11]` jump directly to stages **F..A** (`SW[15]=F` .. `SW[11]=A`); `CPU_RESETN` resets the game; `BTNU/D/L/R/C` + `SW[1:0]` remain active as hardware backup.

## Verification (Vivado 2024.2)
- **Helpers / demo (branch `feature/helpers-autoplay`):** SHUFFLE (`R` / `SW[9]` / SHUF button) re-deals unused tray blocks with shapes that fit, HAMMER (`H` / `SW[8]` / HAMR button) removes one block; 1 of each per game, +1 SHUFFLE for 2+ lines at once, +1 HAMMER per bomb defuse, max 3. A "no block fits" prompt replaces GAME OVER while helpers are left. A rules card explains each new grade before it starts. Grade B/A add Ice 2 (needs 2 clears). `SW[7]` = auto play for the demo. See `docs/CONTROLS.md`.
- **Simulation:** `powershell -ExecutionPolicy Bypass -File scripts/run_xsim_tests.ps1` -> **24/24 PASS** (`xvlog`/`xelab`/`xsim`, including end-to-end PS/2 mouse drag-and-drop, USB keyboard gameplay, and `SW[15:11]` demo switches in `tb_game_full`).
- **Visual Audit:** Curated 640x480 captures in `sim/screen_start.png`, `sim/screen_play.png`, `sim/screen_quiz.png`, `sim/screen_over.png`, `sim/screen_win.png`.
- **Hardware Build (2-Phase Low-Memory Flow):**
  1. `vivado -mode batch -source scripts/synth_checkpoint.tcl -nojournal -nolog`
  2. `vivado -mode batch -source scripts/impl_only.tcl -nojournal -nolog`
  3. Program board: `vivado -mode batch -source scripts/program.tcl -nojournal -nolog`
