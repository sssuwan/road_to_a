# Road to A — Project Proposal (CPE222 Final Project, Group G11)

> The submitted project proposal in Markdown. The final game follows it; changes made during the build are listed in the README ("Changes from the proposal").

---

## 1. Project Info

- **Course:** CPE222 Digital Electronics and Logic Design — Final Project (Project Proposal)
- **Group:** G11
- **Project name:** *Road to A – A Grade-Climbing Block Puzzle on the Nexys A7*

| # | Name | Student ID |
|---|------|-----------|
| 1 | Sukrita Jiaranantranon | 68070503459 |
| 2 | Issarhiya Singcharoenchai | 68070503461 |
| 3 | Phachara Nimittakunchai | 68070503475 |
| 4 | Suphakan Suwan | 68070503481 |
| 5 | Sutharos Siriton | 68070503492 |

---

## 2. What the System Does

Road to A is a single-player block puzzle, written entirely in Verilog and shown on a VGA monitor (640×480, 60 Hz). The player is a student who starts at grade F and must climb to grade A to meet the professor.

**Base game:** an 8×8 board. The player places one of **three tray blocks** with a cursor; every **full row or column** is cleared for points. Each new grade adds one hardware "hazard".

### 2.1 Grade progression

| Grade | Reached at | What is added |
|-------|-----------|---------------|
| F | start | Basic rules: place blocks, clear lines, score |
| D | 150 points | 20-second move timer; **Freeze**: 3 placed cells freeze for 40 s, and a full line with ice in it cannot be cleared until it melts |
| C | 400 points | **Bomb**: a bomb cell with a countdown of 8 moves. Clear its row or column in time to defuse it (+50). At 0 it explodes, clears its row and column, and a logic quiz appears |
| B | 750 points | Freeze and Bomb together |
| A | 1200 points | A new bomb appears as soon as the last one ends. *Stretch goal:* the board rotates 90° every 40 s |
| Win | 2000 points | "YOU GOT AN A" ending screen with the professor |

Grade start scores (used for clamping/demotion): **F=0, D=150, C=400, B=750, A=1200**.

### 2.2 Logic quiz

After an explosion, the hardware generates a question such as `1011 XOR 0110 = ?` from random 4-bit numbers and one of **AND, OR, XOR, 4-bit ADD**. The player sets the 4-bit answer on `SW[3:0]` and presses `BTNC` within **15 s**.

- Correct → **+30 points**.
- Wrong answer or timeout → student **drops one grade**; score goes back to that grade's starting score.

### 2.3 Scoring

| Event | Points |
|-------|--------|
| Cell placed | +1 per cell |
| Lines cleared in one move (n lines) | +10 × n² → 10, 40, 90, … |
| Bomb defused | +50 |
| Correct quiz answer | +30 |
| Move timer runs out | −20 (never below the current grade's starting score) |
| Cells removed by explosion | 0 |

Score saturates at 9999.

### 2.4 Controls

| Input | Function |
|-------|----------|
| BTNU / BTND / BTNL / BTNR | Move cursor one cell per press |
| SW[1:0] | Select tray block (00/01/10 = slot 0/1/2; 11 = none) |
| BTNC | Place block; submit quiz answer; start new game after GAME OVER / WIN |
| SW[3:0] | 4-bit quiz answer (only while quiz screen is open) |
| SW[14:12] | Demo switch: start grade after reset (000 F, 001 D, 010 C, 011 B, 100 A) |
| SW[15] | Reset game (FSM → INIT from any state) |

**Game ends** when no tray block fits anywhere (**GAME OVER**) or when score reaches 2000 (**WIN**).

---

## 3. Expected Demo (what the examiner sees/tests)

- Board, tray, score, current grade and the F → A journey bar on the monitor with a stable 640×480 @ 60 Hz picture.
- BTNU/D/L/R move the **ghost block** one cell per press; **green** where the block fits, **red** where it doesn't. BTNC on green places the block.
- Full rows and columns are cleared; score rises by the expected amount on screen and on the 7-segment display.
- Reaching 150 points promotes F → D: the journey bar moves, and the grade letter changes on the 7-segment display and LED[4:0].
- **Grade D:** 20 s move timer counts down; frozen cells appear **light blue**, block the line clear, and melt after 40 s.
- **Grade C:** a bomb appears with its countdown. Clearing its line defuses it; letting it reach 0 makes it explode and opens the quiz screen.
- **Quiz:** right answer on SW[3:0] gives +30; wrong answer drops the grade by one.
- **Grade B:** freeze and bomb work together.
- SW[14:12] starts directly at any grade; SW[15] resets.
- GAME OVER appears when no block fits; BTNC starts a new game.
- Self-checking testbenches print PASS for every main module.

---

## 4. Screen Layout

![Play screen in the proposal](proposal_play_screen.png)
![Quiz screen in the proposal](proposal_quiz_screen.png)

**Screen 1 — play screen** (example: grade B with ice and a bomb). Contents: `SCORE 0820`, `GRADE B`, `NEXT: A AT 1200`, `MOVE TIME 17 s`, `BOMB: 5 MOVES`, `ICE MELTS IN 32 s`; top journey bar `F – D – C – [B = YOU] – A – stick-figure PROF`; legend (frozen/ice cell = blue, bomb = red circle with moves left, ghost = green outline); note "row is full, but ice stops it being cleared"; tray with 3 slots labelled `slot 0`, `slot 1 (selected)`, `slot 2`.

**Screen 2 — logic quiz** (after explosion): red-bordered box with `BOMB EXPLODED! LOGIC QUIZ`, question `1011 XOR 0110 = ?`, `YOUR ANSWER (SW3 to SW0): 1101`, `TIME LEFT: 12 s`, `PRESS BTNC TO SUBMIT`, `correct: +30 | wrong or timeout: drop from B to C`. Board is hidden and move/ice timers pause while quiz is open. Score and grade remain visible at top.

**Other screens (same layout):** GAME OVER (grade reached + score + "PRESS BTNC") and WIN ("YOU GOT AN A" with the professor).

### 4.1 Pixel geometry (all aligned to 32-px or 16-px cells → shifts only)

| Area | Pixels |
|------|--------|
| Board | x 192–447, y 64–319 (8×8 cells of 32 px) |
| Top bar (journey bar) | y 8–47 |
| Status panel | x 24–175 |
| Tray | y 352–447, three 96×96 slots |
| Quiz box | x 112–527, y 120–360 |
| Character grid | 80×30 chars, font 8×16 |

Cell index: `col = (x-192)>>5`, `row = (y-64)>>5`.

> Not specified in the proposal (decide/confirm): exact x positions of the 3 tray slots (suggested: x = 160, 272, 384 → 96 px wide, 16 px gaps, centred on 320); exact colour palette beyond: ghost green/red, ice light blue, bomb red; 3-bit colour per placed cell.

---

## 5. Nexys A7 Resource Usage

| Resource | Dir | Use |
|----------|-----|-----|
| CLK100MHZ | In | 100 MHz; `clk_gen` makes one 25 MHz clock for whole design (VGA pixel clock too) |
| BTNU/BTND/BTNL/BTNR | In | Cursor move (synchronised, debounced, one pulse per press) |
| BTNC | In | Place block; submit quiz; new game after GAME OVER/WIN |
| SW[1:0] | In | Select tray block 0/1/2 (11 = none) |
| SW[3:0] | In | 4-bit quiz answer, only while quiz open |
| SW[14:12] | In | Start grade after reset (000 F, 001 D, 010 C, 011 B, 100 A) |
| SW[15] | In | Reset |
| VGA (R/G/B[3:0], HS, VS) | Out | 640×480 @ 60 Hz, 12-bit colour |
| 7-segment (AN[7:0], CA–CG) | Out | Digits 7–6: move timer; digit 5: grade letter (F, d, C, b, A); digit 4: bomb countdown (blank if none); digits 3–0: score |
| LED[4:0] | Out | Grade progress: one more LED per grade F→A |
| LED[13] | Out | Ice on board |
| LED[14] | Out | Bomb active |
| LED[15] | Out | ON = GAME OVER, blinking = WIN |
| RGB LED LD16 (stretch) | Out | Blinks red when bomb has ≤ 2 moves left |
| Audio jack (stretch) | Out | Short PWM sound effects |

No external modules on the 3.3 V I/O pins.

---

## 6. Module Diagram

![Module diagram in the proposal](proposal_module_diagram.png)

Block layout (top → bottom):

1. **Board pins in:** `CLK100MHZ`; `BTNU, BTND, BTNL, BTNR, BTNC`, `SW[15:12]`, `SW[3:0]`.
2. **`clk_gen`** (25 MHz for every module) · **`input_conditioner`** (sync, 10 ms debounce, one pulse) · **`tick_gen`** (1 Hz tick, `TICK_CYCLES`).
3. **Game core** with three columns:
   - *Board datapath:* `board_reg`, `shape_rom`, `placement_check`, `line_clear`, `rotate90` (stretch, dashed)
   - *Control:* `game_ctrl` (main FSM, 15 states), `level_ctrl` (grade FSM F→A up and down), `score_unit` (clamp, max 9999)
   - *Hazards and quiz:* `freeze_ctrl`, `bomb_ctrl`, `quiz_gen`, `sec_timer` ×3 (20 s, 40 s, 15 s), `lfsr16`
4. **Video path** (reads `game state`): `vga_sync`, `font_rom`, `renderer`, `text_layer` → `VGA_R/G/B[3:0], HS, VS`.
5. **7-segment display** (reads `score, grade, timers`): `bin2bcd` → `seg7_driver` → `AN[7:0], CA–CG`.
6. **LED[15:0]** driven by `top` from game state.

Connections: `input_conditioner` → button pulses + switches → `game_ctrl`; `tick_gen` → 1 s tick → timers; game core → video path and 7-seg (read only).

---

## 7. Module Descriptions

| Module | What it does | Type |
|--------|--------------|------|
| `top` | Connects all modules to board pins; drives LED[15:0] | Structural |
| `clk_gen` | 100 MHz → 25 MHz with an MMCM (from LAB10) | Given |
| `tick_gen` | One-clock pulse every second; parameter `TICK_CYCLES` (25,000,000 on board, 10 in sim) | Counter |
| `input_conditioner` | 2-FF sync, ~10 ms debounce, one pulse per press for 5 buttons; switch sync | Sequential |
| `game_ctrl` | Main game FSM (Section 8) and the game-over search FSM | FSM |
| `level_ctrl` | Grade register F, D, C, B, A; promotes at 150/400/750/1200; demotes on failed quiz; start grade from SW[14:12]; enables the hazards of each grade | FSM |
| `score_unit` | Adds/subtracts points; never below current grade's start score; saturates at 9999 | Sequential |
| `board_reg` | 64-bit occupied mask, 3-bit colour per cell, 64-bit ice mask; place, clear, explode, melt, rotate | Register |
| `shape_rom` | 16 shapes as 5×5 bit masks, one colour each | ROM |
| `placement_check` | Shifts shape to cursor as a 64-bit mask; fits = inside board AND `(mask & board) == 0` | Combinational |
| `line_clear` | Finds full rows/columns in parallel, skipping lines with ice; outputs clear mask and n | Combinational |
| `rotate90` (stretch) | `new[r][c] = old[7-c][r]` for board, colour, ice, bomb position | Combinational (wiring) |
| `freeze_ctrl` | Picks 3 random placed cells (≤ 64 tries) and runs the 40 s melt timer | Sequential |
| `bomb_ctrl` | Bomb position and move countdown; detects defuse (its line cleared) and explosion (count 0) | Sequential |
| `quiz_gen` | Picks A, B (4-bit) and op (AND, OR, XOR, 4-bit ADD) from LFSR; compares SW[3:0] with answer; 15 s limit | Seq + comb |
| `sec_timer` | Generic down-counter in seconds, parameter `START`; used 3× (move 20 s, ice 40 s, quiz 15 s) | Counter, reused |
| `lfsr16` | 16-bit LFSR, taps 16, 15, 13, 4 | Sequential |
| `vga_sync` | 640×480 @ 60 Hz timing, x/y counters (LAB10) | Sequential |
| `font_rom` | 8×16 bitmaps for 0–9, A–Z and a few symbols | ROM |
| `text_layer` | Places strings/numbers of each screen on an 80×30 character grid | Combinational |
| `renderer` | Layers board, ice, bomb, ghost, tray, journey bar and text into a 12-bit colour; registered outputs | Comb + register |
| `bin2bcd` | Score and timers to BCD (double dabble) | Combinational |
| `seg7_driver` | Scans the 8 digits; shows grade as F, d, C, b, A | Sequential |

---

## 8. Main Game FSM (`game_ctrl`) — 15 states

`SW[15]` sends the FSM to `INIT` from any state.

| State | What happens | Next state |
|-------|--------------|-----------|
| `INIT` | Clear board, ice, bomb and score; take the start grade; fill the tray | `CHECK` |
| `PLAY` | Cursor moves; SW[1:0] picks a block; timers run | `PLACE` on BTNC if the block fits; `TIMEOUT` when move timer ends; `MELT` when ice timer ends; `ROTATE` in grade A (stretch) |
| `PLACE` | Write the block, +1 per cell, bomb count −1, mark slot used | `CLEAR` |
| `CLEAR` | Clear full lines without ice, +10×n²; a bomb in a cleared line is defused (+50) | `BOMB` |
| `BOMB` | Check the bomb count | `EXPLODE` if 0; else `HAZARD` |
| `EXPLODE` | Clear the bomb's row and column, no points | `QUIZ` |
| `QUIZ` | Show the question; 15 s; other timers paused | `HAZARD` (correct: +30; wrong or timeout: `level_ctrl` demotes) |
| `HAZARD` | Add ice or a bomb by the grade rules (Section 9) | `LEVEL` |
| `LEVEL` | `level_ctrl` checks the thresholds | `WIN` at 2000 points; `REFILL` if all 3 slots used; else `CHECK` |
| `REFILL` | 3 new shapes from the LFSR | `CHECK` |
| `CHECK` | Try every unused block at all 64 positions (at most 192 clocks) | `PLAY` if one fits; else `GAME_OVER` |
| `TIMEOUT` | −20 points, restart the move timer | `PLAY` |
| `MELT` | Remove all ice | `CLEAR` (lines held by ice are cleared now) |
| `ROTATE` (stretch) | Rotate board, colours, ice, bomb by 90° | `CHECK` |
| `GAME_OVER` / `WIN` | End screen; LED[15] on or blinking | `INIT` on BTNC |

### 8.1 Level FSM (`level_ctrl`)

States: F, D, C, B, A (+ WIN decided by `game_ctrl` at 2000). Up-thresholds: F→D 150, D→C 400, C→B 750, B→A 1200. Down: on failed quiz, grade − 1 and score set to that grade's start score. Start grade loaded from SW[14:12] on INIT. Outputs per grade enable: move timer, ice, bomb.

---

## 9. Hazard Rules

| Hazard | Grades | When it appears | What it does |
|--------|--------|-----------------|--------------|
| Move timer | D, C, B, A | Every move | 20 s per move; at 0 → −20 points |
| Ice | D, B, A | After every 5 moves, if no ice on board | 3 random placed cells freeze for 40 s; lines with ice are not cleared |
| Bomb | C, B, A | Grades C and B: 3 moves after the last bomb ended; grade A: right away | Placed on a random empty cell with a count of 8 moves |

**Interaction rules:** a line with ice is not cleared; a bomb is defused when its line clears; melting re-runs the line check; random-cell search is capped at 64 tries (skip the hazard that move if none found; test with a full board).

---

## 10. Stretch Goals (only after promised features work)

- **Board rotation (grade A):** every 40 s, 3-second warning, then board, ice and bomb rotate 90° clockwise; pure rewiring `new[r][c] = old[7-c][r]`, one clock.
- **Bomb warning light:** RGB LED LD16 blinks red when bomb has ≤ 2 moves left.
- **Sound:** short PWM tones for place, line clear, explosion, promotion via mono audio jack.

**Further ideas:** more quiz types (hex→binary, two's complement, random-gate truth tables); session high score on 7-seg and professor animation on win; two-player split-board race.

---

## 11. Risks and Mitigation

| Risk | Type | Mitigation |
|------|------|-----------|
| Too many features for time | Time | Promised (F→B, quiz) vs stretch split. Build order: base game → grades/timers → freeze → bomb + quiz → extras. Every step is a working demo |
| Exams until 4 Dec; files due 10 Dec | Time | Base game, grades, timers done by 30 Nov; during exams only testbenches; hazards + quiz on board 5–8 Dec; report + video 9–10 Dec |
| Vivado doesn't run on Macs (Apple silicon) | Tools | Simulate with Icarus Verilog + GTKWave; synthesize in lab CPE 1119; any lab PC can build from GitHub repo |
| 40 s / 20 s timers too slow to simulate | Verification | `tick_gen` parameter `TICK_CYCLES` (25,000,000 board / 10 sim) |
| Random free-cell search never ends on a full board | Technical | Limit 64 tries; skip hazard if none; test with full board |
| Freeze, bomb, line clear interact unexpectedly | Technical | Clear rules above; one testbench per case on known boards |
| Button bounce | Technical | 2-FF sync, ~10 ms debounce, one-clock pulse |
| Timing failure as renderer grows | Technical | One 25 MHz domain, registered VGA outputs, 32/16-px cells (shifts only); check WNS ≥ 0 after every build |
| Board damaged / no monitor on demo day | Hardware | Board kept in box with one member; book VGA monitor from Hardware House a week early |

---

## 12. Hardware List

| Component | Price (THB) | Qty | Remark |
|-----------|-------------|-----|--------|
| Nexys A7-100T FPGA board (+ USB-A to Micro-B cable) | – | 1 | Loaned from the department |
| Monitor with VGA input + VGA cable | – | 1 | Borrowed from Hardware House or own |
| Headphones / powered speaker (3.5 mm) | – | 1 | Member's own; only for sound stretch goal |

---

## 13. References and Differences

**Third-party code / references**
1. CPE222 LAB10 VGA Pattern: reuse `clk_gen.v` and group's LAB10 `vga_sync`.
2. Digilent, *Nexys A7 Reference Manual*.
3. Digilent, `Nexys-A7-100T-Master.xdc` (github.com/Digilent/digilent-xdc): pin constraints.
4. VGA 640×480 @ 60 Hz VESA timing (tinyvga.com/vga-timing/640x480@60Hz).
5. Mano & Ciletti, *Digital Design with an Introduction to the Verilog HDL*, 5th ed.
6. P. Chu, *FPGA Prototyping by Verilog Examples* (font-ROM idea only; no code copied).
7. Xilinx XAPP052 (LFSR taps).
8. *Block Blast!* by Hungry Studio (idea of placing blocks and clearing lines only; no code/assets).

**Original contributions:** grade progression F→A with journey bar; freeze hazard (64-bit ice mask, bounded random search, 40 s melt, ice-aware line clear); bomb hazard (countdown, defuse detection, row+column explosion); hardware logic quiz from LFSR; board rotation (stretch); own 16-shape 5×5 ROM, one-clock placement checker, parallel line clear, hardware game-over search, scoring rule, font ROM, 7-seg display of timer/grade/bomb/score; demo switch; self-checking testbenches with fast-tick parameter.

---

## 14. Work Split

| Member | Responsibilities |
|--------|------------------|
| 1. Sukrita Jiaranantranon | `game_ctrl` main FSM, `level_ctrl`, `score_unit`, integration in `top` |
| 2. Issarhiya Singcharoenchai | `input_conditioner`, `tick_gen`, `sec_timer`, demo switch, `bin2bcd`, `seg7_driver`, LEDs, XDC constraints |
| 3. Phachara Nimittakunchai | `board_reg`, `shape_rom`, `placement_check`, `line_clear`, `freeze_ctrl`, `bomb_ctrl`, `lfsr16`, game-over search, `rotate90` (stretch) |
| 4. Suphakan Suwan | Game-rule spec, `quiz_gen`, testbenches (every module + full game), GitHub repo + README, report and demo video lead |
| 5. Sutharos Siriton | `vga_sync`, `renderer`, journey bar, quiz/win/game-over screens, `font_rom`, `text_layer` |
