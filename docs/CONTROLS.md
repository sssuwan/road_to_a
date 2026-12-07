# Controls and how to play

## Physical controls
- **USB HID Port J5 (`PS2_CLK` F4 + `PS2_DATA` B2 — Mouse OR Keyboard auto-detected)**:
  - **Boot HID protocol** (wired USB optical mouse or USB keyboard recommended; wireless only if dongle natively speaks Boot HID).
  - Live status shown on screen (`USB J5: MOUSE OK!` / `KEYBD OK!` / `WAIT...`) and RGB LED LD16 (`LED16_G` solid=Mouse / blink=Keyboard, `LED16_B` flashes on any PS/2 byte received).
  - **USB Mouse (Primary)**:
    - **START / GAME OVER / WIN**: Left-click anywhere to start / continue.
    - **PLAY**: Click & hold a block in **SLOT 1 / 2 / 3**, drag onto the **8x8 board**, and release to place (right-click cancels drag or cycles unused slot; left-clicking a board cell with a slot selected also places).
    - **QUIZ**: Click the 4 visual switches (`SW3..SW0`) to toggle answer bits, then click **`CLICK / SPACE / BTNC TO SUBMIT`** (or right-click).
  - **USB Keyboard (Fallback)**:
    - **Move cursor**: `W / A / S / D` or Arrow keys.
    - **Select tray block**: `1`, `2`, `3` (or `Q` / `E` / `Tab` to cycle unused slot).
    - **Confirm / Start / Place / Submit / Continue**: `Space` or `Enter`.
    - **Quiz answer bit toggles**: `Z`, `X`, `C`, `V` toggle bits `SW3..SW0` (`Z`=bit 3 .. `V`=bit 0).
    - **Helpers**: `R` = SHUFFLE, `H` = HAMMER (hammer mode: move with arrows, `Space` smashes, `H` again cancels).
- **CPU_RESETN (red CPU RESET button, pin C12)**: only hardware reset (`rst_n = CPU_RESETN & locked`, 3-FF synchronized on 25 MHz `clk`). VGA pixel clock (`MMCME2_BASE`) stays locked so the monitor never drops sync during reset. `SW[15]` no longer resets.
- **SW[15:11] (Demo Cheat Stage Jump Switches)**:
  - `SW[15]` = Grade F (0), `SW[14]` = Grade D (150), `SW[13]` = Grade C (400), `SW[12]` = Grade B (750), `SW[11]` = Grade A (1200).
  - On START screen: selects starting grade. During PLAY / QUIZ / GAME OVER / WIN: flipping any switch `SW[15:11]` UP jumps immediately to that stage cleanly.
- **SW[10]**: mute PWM audio SFX (0 = sound ON, 1 = muted).
- **SW[9] / SW[8] (helpers)**: flip UP once = use one SHUFFLE / HAMMER (edge triggered, flip down before the next use). Same as keyboard `R` / `H` or clicking the `SHUF:n` / `HAMR:n` buttons on the REPORT CARD.
- **SW[7] (auto play for the demo)**: UP = the game plays itself (best placement every 0.5 s, answers the quiz correctly, uses SHUFFLE when stuck, skips START / info cards / GAME OVER by itself). Show mode: while SW7 is up the game never ends in GAME OVER; when no block fits and no SHUFFLE is left, auto play takes a free SHUFFLE (once per placement); if the board is so full that even that does not help, it erases the two middle rows (rows 3 and 4, not the bomb), so a demo runs F -> D -> C -> B -> A -> WIN (about 4 to 5 minutes on the board). DOWN = normal play. The player can still play while it is on.
- **Rules card (click PPEEM or flip SW[6] either way)**: during PLAY shows the rules of the current grade (F..A, the same card as when a grade starts, titled "GRADE X  THE RULES"). Click / Space / BTNC / SW6 again goes back to the game; the move, ice and rotation timers wait while it is open.
- **Backup Physical Controls**: `SW[1]` / `SW[2]` / `SW[3]` select tray SLOT 1 / 2 / 3 (flip either way, edge triggered; ignored during the quiz where `SW[3:0]` is the answer), `BTNU/D/L/R` moves cursor, `BTNC` places / submits / confirms, `SW[3:0]` sets 4-bit quiz answer (XOR-combined with clicked visual switches).

## Outputs
- VGA 640x480@60: exam papers on a blue-grey desk. Graph-paper board with sticky-note blocks, REPORT CARD (score, grade, timers, helpers) and CHEAT SHEET (legend) panels, the grade road F..A with the goose walking to the professor, tray of 3 index cards, the bomb drawn as a "POP QUIZ" alarm clock, quiz sheet with clickable switches, GAME OVER report card graded by the teacher, WIN certificate with the graduate goose. The START cover shows the best score since power-on.
- 7-seg (active low, AN[7] leftmost -> AN[0] rightmost): digits 7-6 move timer (`--` in F), digit 5 grade letter (F,d,C,b,A), digit 4 bomb countdown (blank if inactive), digits 3-0 score.
- LED[4:0]: grade progress (F->A). LED[7:5]: unused tray slots. LED[12:8]: live button press indicators. LED[13]: ice on board. LED[14]: bomb active. LED[15]: on=GAME OVER, blinking=WIN.
- RGB LED LD16 (`LED16_R`): blinks red when bomb has <= 2 moves left.
- Audio jack (`AUD_PWM`, `AUD_SD`): short PWM sound effects: pencil scratch on place, line clear, bomb defuse, explosion, quiz right / wrong, school chime on grade up, rotation tick, win and game over.

## Rules
1. Click screen (or press BTNC) on START to play. Drag 1 of 3 blocks from the tray onto the 8x8 board (+1/cell). Full rows/cols (without ice) clear for `+10*n^2`. Reach 2000 points to WIN.
2. When no unused block fits anywhere: if a helper is left, a "NO BLOCK FITS ANYWHERE!" box asks to use SHUFFLE (R / SW9 / SHUF button) or HAMMER (H / SW8 / HAMR button); you must use one (BTNC / Space / clicks elsewhere no longer give up), the SHUF / HAMR buttons blink orange; they also blink when the move timer is at 5 s or less. With no helpers left -> GAME OVER. Click / press BTNC -> START -> Play again (or flip any `SW[15:11]` to demo jump immediately).
3. Grade D/B/A: 20 s move timer (timeout -20, floor = grade start); Ice every 5 moves if none on board (3 cells freeze 40 s, block line clear; melting re-runs line clear).
4. Grade C/B/A: bomb with 8-move countdown; clear its line to defuse (+50); at 0 it explodes (row+column cleared) and opens a 15 s logic quiz.
5. Quiz: click visual switches (or set `SW[3:0]`) to the 4-bit answer (AND/OR/XOR/4-bit ADD) and click SUBMIT (or press BTNC) within 15 s; correct +30, wrong/timeout drops one grade (never below F) and resets score to that grade's floor.
6. Grade A stretch goal: every 40 s, board, ice, and bomb rotate 90 deg clockwise. 3 s warning: big "ROTATE IN 3!" countdown banner over the board (see-through), grid lines and board edge flash orange / red, the board shakes 2 px left / right, a tick sound every second, plus the status line "ROTATE IN 3S".
7. Helpers (start of every game: 2 SHUFFLE + 2 HAMMER, max 3 each): clearing 2+ lines in one move = +1 SHUFFLE; defusing a bomb = +1 HAMMER.
   - SHUFFLE: every unused tray slot gets a new, different shape that fits somewhere on the board (used slots stay).
   - HAMMER: pick one occupied cell (mouse hover + click, or arrows/BTN + BTNC/Space) and remove it. Empty cells and the bomb are refused; right click / H / SW8 cancels without using it.
   - Timers stop while a helper screen is open.
8. Tray blocks (easier play): new tray blocks are weighted toward small shapes (single, domino, 3-line, small L) so the board fills more slowly; all proposal numbers (timers, ice, bomb, quiz, scores, grade thresholds) are unchanged.
9. Grade info cards: after every promotion cutscene (and when starting above F with SW[15:11]) a card explains the new rules of that grade. The game waits until click / Space / BTNC.
