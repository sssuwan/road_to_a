# Road to A

A grade-climbing block puzzle in Verilog for the Digilent **Nexys A7-100T** (`xc7a100tcsg324-1`), shown on **VGA 640x480 @ 60 Hz**.
CPE222 Digital Electronics and Logic Design, Final Project, Group G11.

| START | PLAY | LOGIC QUIZ |
|---|---|---|
| ![START](sim/screen_start.png) | ![PLAY](sim/screen_play.png) | ![QUIZ](sim/screen_quiz.png) |

| Grade A rotation warning | GAME OVER | WIN |
|---|---|---|
| ![Grade A](sim/screen_gradeA_warn.png) | ![GAME OVER](sim/screen_over.png) | ![WIN](sim/screen_win.png) |

## The game

The player is a student (a goose) who starts at grade **F** and has to reach **A** by placing blocks on an 8x8 board. Every grade adds a hardware hazard.

- Drag one of the 3 tray blocks onto the board: **+1 point per cell**. A full row or column clears for **10 x n²** points (n = lines cleared at once).
- Grades: **F 0, D 150, C 400, B 750, A 1200, WIN at 2000** points. The goose walks along the grade road and picks up one school item per grade (D backpack, C necktie, B sunglasses, A golden backpack).
- **Move timer (D, B, A):** 20 s per move, a timeout costs 20 points (never below the start score of the grade).
- **Ice (D, B, A):** every 5 moves, 3 cells freeze for 40 s. A row or column with ice cannot clear.
- **Bomb (C, B, A):** counts down by one each move from 8. Clear its row or column to defuse it (+50). At 0 it explodes (row and column destroyed) and a **15 s logic quiz** opens (AND / OR / XOR / ADD on 4 bits): right = +30, wrong or too late = down one grade.
- **Board rotation (A, stretch goal):** every 40 s the board, ice and bomb turn 90° clockwise, with a 3 s warning (countdown banner, flashing grid, board shake, tick sound).
- **Helpers:** each game starts with 2 SHUFFLE and 2 HAMMER (max 3). Clearing 2+ lines at once gives a SHUFFLE, defusing a bomb gives a HAMMER. When no block fits, the game asks you to use one before it ends.
- **GAME OVER** when no block fits and no helper is left: the report card is graded by the teacher and the goose loses the job. **WIN**: the goose graduates.

Full rules: [docs/CONTROLS.md](docs/CONTROLS.md). The original proposal: [docs/spec/proposal.md](docs/spec/proposal.md).

## Controls

| Input | Action |
|---|---|
| USB mouse on J5 | Drag a block from the tray to the board, click to start / continue / submit, click PPEEM for the rules card |
| USB keyboard on J5 | `WASD` / arrows move, `1 2 3` select a slot, `Space` / `Enter` place / confirm, `Z X C V` quiz bits, `R` SHUFFLE, `H` HAMMER |
| `BTNU / BTND / BTNL / BTNR` | Move the cursor |
| `BTNC` | Place / confirm / submit |
| `SW1 / SW2 / SW3` | Select tray SLOT 1 / 2 / 3 (flip either way) |
| `SW3..SW0` | Quiz answer (on the quiz page) |
| `SW6` | Rules card of the current grade |
| `SW7` | Auto play for the demo (plays F to WIN by itself) |
| `SW8 / SW9` | HAMMER / SHUFFLE |
| `SW10` | Mute sound |
| `SW15..SW11` | Demo: start at / jump to grade F, D, C, B, A |
| `CPU_RESETN` | Reset |

Outputs: the 7-segment display shows move timer, grade, bomb count and score. `LED[4:0]` grade progress, `LED[7:5]` unused tray slots, `LED13` ice, `LED14` bomb, `LED15` GAME OVER / WIN, `LD16` blinks red when the bomb has 2 moves or less. Sound on the audio jack.

## Build and program the board (Vivado 2024.2)

From the project folder:

```
vivado -mode batch -source scripts/build.tcl
vivado -mode batch -source scripts/program.tcl
```

`build.tcl` reads `rtl/*.v`, `rtl/*.mem` and `constraints/nexys_a7.xdc`, runs synthesis, place and route, and writes `build/top.bit` and the timing report `sim/timing.rpt` (check **WNS >= 0**). `program.tcl` loads the bitstream over USB/JTAG.
On a PC with little memory use the two-step flow instead: `scripts/synth_checkpoint.tcl`, then `scripts/impl_only.tcl`.

Vivado GUI: create an RTL project for `xc7a100tcsg324-1`, add every file in `rtl/` (including the two `.mem` files) as design sources and `constraints/nexys_a7.xdc` as the constraint, set `top` as the top module, then Generate Bitstream and program the device in Hardware Manager.

## Simulation and tests

Every module has a self-checking testbench in `tb/` that prints `PASS <module>` or `FAIL <module>: reason`, plus full-game tests (`tb_game_full`, `tb_helpers`, `tb_top`).

```
scripts/run_tests.sh                                                  # Icarus Verilog (macOS / Linux)
powershell -ExecutionPolicy Bypass -File scripts/run_xsim_tests.ps1   # Vivado xsim (Windows)
```

Current result: **26 / 26 PASS** (Icarus Verilog).

## Project layout

```
rtl/            Verilog sources (top.v is the top module) + ROM data (.mem)
tb/             self-checking testbenches
constraints/    nexys_a7.xdc pin constraints
scripts/        Vivado build / program scripts, test runners, gen_assets.py (makes the font, text and sprite ROMs)
image_source/   source pictures for the goose and PPEEM sprites
sim/            screenshots of every screen
docs/           CONTROLS.md (rules and controls), DESIGN.md (how it works), INTERFACES.md (module ports), spec/ (proposal)
```

## Changes from the proposal

- Tray slot select moved from `SW[1:0]` (00 / 01 / 10) to one switch per slot, `SW1 / SW2 / SW3`, which is easier to use. A USB mouse and keyboard were added as the main controls; the buttons still work.
- Easier play without changing any rule number: new tray blocks favour small shapes, and the SHUFFLE / HAMMER helpers were added.
- Added for the demo: auto play (`SW7`), rules card (`SW6` / PPEEM), grade jump switches, exam-paper theme, sound effects.

See [docs/DESIGN.md](docs/DESIGN.md) for how it works and why.

## Team (Group G11)

Sukrita Jiaranantranon, Issarhiya Singcharoenchai, Phachara Nimittakunchai, Suphakan Suwan, Sutharos Siriton.

References: CPE222 LAB10 (`clk_gen`, `vga_sync`), Digilent Nexys A7 reference manual and master XDC, VESA 640x480 @ 60 Hz timing, Xilinx XAPP052 (LFSR taps). The block placing idea comes from *Block Blast!*; no code or assets were copied.
