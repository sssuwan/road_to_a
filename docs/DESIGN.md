# How Road to A works

## Clock and reset

- One clock domain: `clk_gen` turns the 100 MHz board clock into **25 MHz** with an `MMCME2_BASE` + `BUFG`. The same clock is the VGA pixel clock.
- Slow events use enables, not new clocks: `tick_gen` gives a 1-clock pulse every second (`TICK_CYCLES` = 25,000,000 on the board, small in simulation), and `sec_timer` counts down the move (20 s), ice (40 s), rotation (40 s) and quiz (15 s) timers.
- `CPU_RESETN` is the only reset. It is synchronised to the 25 MHz clock; the MMCM stays locked, so the monitor keeps its picture during a reset.

## Modules

| Module | Job |
|---|---|
| `top` | Wires everything, pins, switch / button edges, LED outputs |
| `input_conditioner` | Debounces the 5 buttons, 1-clock pulse per press |
| `ps2_hid` | USB mouse on J5 (through the board's USB-to-PS/2 bridge): cursor and buttons. It can also read a keyboard, but the game is played with the mouse only, so no screen or document uses keys |
| `game_ctrl` | **The only module that changes the game.** Main state machine (below) |
| `level_ctrl` | Grade from the score (F 0, D 150, C 400, B 750, A 1200) and which hazards are on |
| `score_unit` | Score register: add, subtract with a floor, reset to a grade start |
| `board_reg` | 8x8 board: occupied bits, colours, ice; place, clear, rotate 90° |
| `shape_rom` | 16 block shapes as 5x5 masks |
| `placement_check` | One-clock check: does this shape fit at this cell |
| `line_clear` | Finds full rows / columns (ice blocks a line) in parallel |
| `freeze_ctrl` | Picks 3 random free cells for ice |
| `bomb_ctrl` | Bomb position and the 8-move countdown |
| `quiz_gen` | Random 4-bit AND / OR / XOR / ADD question, 15 s timer, checks the answer |
| `lfsr16` | Pseudo-random numbers |
| `sec_timer`, `tick_gen` | Second timers |
| `bin2bcd`, `seg7_driver` | Score / timers on the 7-segment display |
| `vga_sync` | 640x480 @ 60 Hz timing |
| `renderer` | Draws every screen (below) |
| `font_rom` | 6x11 pixel font in 8x16 cells |
| `audio_sfx` | PWM sound effects |

Port lists and shared codes (grade, shape, colour, state numbers): [INTERFACES.md](INTERFACES.md).

## Main state machine (`game_ctrl`)

START → PLAY → PLACE → CLEAR (+ clear animation) → BOMB / HAZARD / LEVEL → REFILL → CHECK → PLAY.

- **CHECK** tests every unused tray block at every cell (3 x 64 positions). If one fits, back to PLAY. If none fits: with a helper left it goes to the "no block fits" prompt (the player must use SHUFFLE or HAMMER); with no helper left, GAME OVER.
- **EXPLODE → QUIZ** when the bomb reaches 0. A wrong answer or timeout drops one grade and resets the score to that grade's start.
- **TIMEOUT** when the move timer runs out (−20 points), **MELT** when the ice timer runs out (line clear runs again), **ROTATE** every 40 s in grade A.
- Extra states for the demo and helpers: grade-up / demote cutscene, new-grade info card, rules card, SHUFFLE, HAMMER, AUTO (auto play scans all 192 placements and picks the best one).
- Video, 7-segment, LEDs and sound only **read** the game state.

## Renderer

- Two pipeline stages at 25 MHz: stage 0 reads the ROMs (text page and sprites in block RAM), stage 1 picks the colour of the pixel.
- `ui_text_rom.mem` holds the fixed text of every screen and the rules cards (8x16 text grid). `sprite_rom.mem` holds the pixel-art sprites (professor, alarm-clock bomb, trophy, ice, goose, graduate goose, jobless goose, club, PPEEM). Both are made by `scripts/gen_assets.py`.
- Numbers, timers, the board, tray, ghosts and effects are drawn from the live game state, so nothing is stored as a frame buffer.
- Work that is not needed per pixel (walker position, slide offsets, button geometry) is registered once per line or per frame to keep the pixel path short.

## Why some things differ from the proposal

- **Slot select on SW1 / SW2 / SW3:** the proposal used `SW[1:0]` = 00 / 01 / 10, which is slow to set during a timed move. One switch per slot (flip either way) is faster. The mouse became the main control.
- **Easier play, same numbers:** every number in the proposal (20 s timer, 3 ice cells for 40 s every 5 moves, 8-move bomb, 15 s quiz, scoring, grade thresholds) is unchanged. New tray blocks favour small shapes, and players get SHUFFLE and HAMMER helpers, because the game felt too hard when we played it.
- **No give-up while a helper is left:** players forgot the helpers, so the "no block fits" prompt makes them use one first.
- **Auto play (SW7) never ends in GAME OVER:** it is for showing the whole game in the demo. When the board is too full even for a free SHUFFLE, it clears the two middle rows.
- **Rotation warning:** the proposal asks for a 3 s warning; it is a banner, a flashing grid, a 2-pixel board shake and a tick sound so players notice it.

## Verification

- 26 self-checking testbenches (`scripts/run_tests.sh`): every module plus full-game runs with mouse, buttons, helpers, quiz, auto play. All PASS.
- Vivado 2024.2 build: met timing on an earlier version of this design (WNS +5.2 ns at 25 MHz). Re-run `scripts/build.tcl` after changes and check WNS >= 0.
