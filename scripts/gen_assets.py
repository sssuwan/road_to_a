#!/usr/bin/env python3
"""Generate pixel-art sprite ROM, UI static text ROM, and crisp bold font_rom.v.

Outputs:
  - rtl/ui_text_rom.mem  (5 screens x 30 rows x 80 cols = 12000 hex bytes)
  - rtl/sprite_rom.mem   (5-bit indexed pixel art sprites, 16384 entries)
  - rtl/font_rom.v       (crisp 6x11 bold pixel font in 8x16 cells)
  - sim/assets_preview.png (preview sheet when PIL is available)
"""

import os
from collections import deque

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RTL = os.path.join(ROOT, "rtl")
SIM = os.path.join(ROOT, "sim")
IMG_SRC = os.path.join(ROOT, "image_source")
os.makedirs(SIM, exist_ok=True)

# ---------------------------------------------------------------------------
# 1. Crisp 6x11 pixel font (placed at cols 1..6, rows 2..12 inside 8x16 cell)
#    Each glyph is 11 strings of 6 chars ('#' = 1, '.' = 0).
# ---------------------------------------------------------------------------
GLYPHS_6X11 = {
    ' ': ["......"] * 11,
    '!': [
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "......",
        "..##..",
        "..##..",
        "......",
    ],
    '#': [
        "......",
        ".#..#.",
        ".#..#.",
        "######",
        ".#..#.",
        ".#..#.",
        "######",
        ".#..#.",
        ".#..#.",
        "......",
        "......",
    ],
    '%': [
        ".##..#",
        ".##.#.",
        "....#.",
        "...#..",
        "..#...",
        ".#....",
        "#.....",
        "#..##.",
        ".#.##.",
        "......",
        "......",
    ],
    '(': [
        "...##.",
        "..##..",
        ".##...",
        ".##...",
        ".##...",
        ".##...",
        ".##...",
        "..##..",
        "...##.",
        "......",
        "......",
    ],
    ')': [
        ".##...",
        "..##..",
        "...##.",
        "...##.",
        "...##.",
        "...##.",
        "...##.",
        "..##..",
        ".##...",
        "......",
        "......",
    ],
    '*': [
        "......",
        "..##..",
        "######",
        ".####.",
        ".#..#.",
        "......",
        "......",
        "......",
        "......",
        "......",
        "......",
    ],
    '+': [
        "......",
        "......",
        "..##..",
        "..##..",
        "######",
        "..##..",
        "..##..",
        "......",
        "......",
        "......",
        "......",
    ],
    ',': [
        "......",
        "......",
        "......",
        "......",
        "......",
        "......",
        "......",
        "..##..",
        "..##..",
        ".##...",
        "......",
    ],
    '-': [
        "......",
        "......",
        "......",
        "......",
        "######",
        "######",
        "......",
        "......",
        "......",
        "......",
        "......",
    ],
    '.': [
        "......",
        "......",
        "......",
        "......",
        "......",
        "......",
        "......",
        "..##..",
        "..##..",
        "......",
        "......",
    ],
    '/': [
        ".....#",
        "....##",
        "...##.",
        "...#..",
        "..##..",
        ".##...",
        ".#....",
        "##....",
        "#.....",
        "......",
        "......",
    ],
    '0': [
        ".####.",
        "##..##",
        "##..##",
        "##.###",
        "######",
        "###.##",
        "##..##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    '1': [
        "..##..",
        ".###..",
        "####..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "######",
        "......",
        "......",
    ],
    '2': [
        ".####.",
        "##..##",
        "....##",
        "...##.",
        "..##..",
        ".##...",
        "##....",
        "##..##",
        "######",
        "......",
        "......",
    ],
    '3': [
        ".####.",
        "##..##",
        "....##",
        "..###.",
        "....##",
        "....##",
        "....##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    '4': [
        "...###",
        "..####",
        ".##.##",
        "##..##",
        "##..##",
        "######",
        "....##",
        "....##",
        "....##",
        "......",
        "......",
    ],
    '5': [
        "######",
        "##....",
        "##....",
        "#####.",
        "....##",
        "....##",
        "....##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    '6': [
        ".####.",
        "##..##",
        "##....",
        "#####.",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    '7': [
        "######",
        "##..##",
        "....##",
        "...##.",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "......",
        "......",
    ],
    '8': [
        ".####.",
        "##..##",
        "##..##",
        ".####.",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    '9': [
        ".####.",
        "##..##",
        "##..##",
        "##..##",
        ".#####",
        "....##",
        "....##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    ':': [
        "......",
        "......",
        "..##..",
        "..##..",
        "......",
        "......",
        "..##..",
        "..##..",
        "......",
        "......",
        "......",
    ],
    '<': [
        "....##",
        "...##.",
        "..##..",
        ".##...",
        "##....",
        ".##...",
        "..##..",
        "...##.",
        "....##",
        "......",
        "......",
    ],
    '=': [
        "......",
        "......",
        "######",
        "######",
        "......",
        "######",
        "######",
        "......",
        "......",
        "......",
        "......",
    ],
    '>': [
        "##....",
        ".##...",
        "..##..",
        "...##.",
        "....##",
        "...##.",
        "..##..",
        ".##...",
        "##....",
        "......",
        "......",
    ],
    '?': [
        ".####.",
        "##..##",
        "....##",
        "...##.",
        "..##..",
        "..##..",
        "......",
        "..##..",
        "..##..",
        "......",
        "......",
    ],
    '[': [
        ".####.",
        ".##...",
        ".##...",
        ".##...",
        ".##...",
        ".##...",
        ".##...",
        ".##...",
        ".####.",
        "......",
        "......",
    ],
    ']': [
        ".####.",
        "...##.",
        "...##.",
        "...##.",
        "...##.",
        "...##.",
        "...##.",
        "...##.",
        ".####.",
        "......",
        "......",
    ],
    '|': [
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "......",
        "......",
    ],
    'A': [
        "..##..",
        ".####.",
        "##..##",
        "##..##",
        "######",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "......",
        "......",
    ],
    'B': [
        "#####.",
        "##..##",
        "##..##",
        "#####.",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "#####.",
        "......",
        "......",
    ],
    'C': [
        ".####.",
        "##..##",
        "##....",
        "##....",
        "##....",
        "##....",
        "##....",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    'D': [
        "####..",
        "##.##.",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##.##.",
        "####..",
        "......",
        "......",
    ],
    'E': [
        "######",
        "##....",
        "##....",
        "#####.",
        "##....",
        "##....",
        "##....",
        "##....",
        "######",
        "......",
        "......",
    ],
    'F': [
        "######",
        "##....",
        "##....",
        "#####.",
        "##....",
        "##....",
        "##....",
        "##....",
        "##....",
        "......",
        "......",
    ],
    'G': [
        ".####.",
        "##..##",
        "##....",
        "##....",
        "##.###",
        "##..##",
        "##..##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    'H': [
        "##..##",
        "##..##",
        "##..##",
        "######",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "......",
        "......",
    ],
    'I': [
        "######",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "######",
        "......",
        "......",
    ],
    'J': [
        "..####",
        "....##",
        "....##",
        "....##",
        "....##",
        "....##",
        "##..##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    'K': [
        "##..##",
        "##.##.",
        "####..",
        "###...",
        "####..",
        "##.##.",
        "##..##",
        "##..##",
        "##..##",
        "......",
        "......",
    ],
    'L': [
        "##....",
        "##....",
        "##....",
        "##....",
        "##....",
        "##....",
        "##....",
        "##....",
        "######",
        "......",
        "......",
    ],
    'M': [
        "##..##",
        "######",
        "#.##.#",
        "#.##.#",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "......",
        "......",
    ],
    'N': [
        "##...#",
        "###..#",
        "####.#",
        "##.###",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "......",
        "......",
    ],
    'O': [
        ".####.",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    'P': [
        "#####.",
        "##..##",
        "##..##",
        "##..##",
        "#####.",
        "##....",
        "##....",
        "##....",
        "##....",
        "......",
        "......",
    ],
    'Q': [
        ".####.",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##.###",
        ".####.",
        "....##",
        "......",
        "......",
    ],
    'R': [
        "#####.",
        "##..##",
        "##..##",
        "##..##",
        "#####.",
        "####..",
        "##.##.",
        "##..##",
        "##..##",
        "......",
        "......",
    ],
    'S': [
        ".####.",
        "##..##",
        "##....",
        ".###..",
        "...##.",
        "....##",
        "....##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    'T': [
        "######",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "......",
        "......",
    ],
    'U': [
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        ".####.",
        "......",
        "......",
    ],
    'V': [
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        ".####.",
        "..##..",
        "..##..",
        "......",
        "......",
    ],
    'W': [
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "##..##",
        "#.##.#",
        "#.##.#",
        "######",
        "##..##",
        "......",
        "......",
    ],
    'X': [
        "##..##",
        "##..##",
        ".####.",
        "..##..",
        "..##..",
        ".####.",
        "##..##",
        "##..##",
        "##..##",
        "......",
        "......",
    ],
    'Y': [
        "##..##",
        "##..##",
        "##..##",
        ".####.",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "..##..",
        "......",
        "......",
    ],
    'Z': [
        "######",
        "....##",
        "...##.",
        "..##..",
        "..##..",
        ".##...",
        "##....",
        "##....",
        "######",
        "......",
        "......",
    ],
}


def gen_font_rom():
    lines = [
        "// AUTO-GENERATED by scripts/gen_assets.py -- crisp 6x11 bold pixel font in 8x16 cells.",
        "module font_rom (",
        "    input  wire [7:0] ch,",
        "    input  wire [3:0] row,",
        "    output reg  [7:0] bits",
        ");",
        "    reg [65:0] glyph;",
        "    always @(*) begin",
        "        case (ch)",
    ]
    for ch_str, rows in sorted(GLYPHS_6X11.items(), key=lambda kv: ord(kv[0])):
        val = 0
        for r in rows:
            for c in r:
                val = (val << 1) | (1 if c == '#' else 0)
        lines.append("            8'h%02X: glyph = 66'h%017X;" % (ord(ch_str), val))
    lines += [
        "            default: glyph = 66'd0;",
        "        endcase",
        "        case (row)",
        "            4'd0, 4'd1, 4'd2, 4'd14, 4'd15: bits = 8'h00;",
    ]
    for i in range(11):
        hi = 65 - i * 6
        lo = hi - 5
        lines.append("            4'd%d: bits = {1'b0, glyph[%d:%d], 1'b0};" % (i + 3, hi, lo))
    lines += [
        "            default: bits = 8'h00;",
        "        endcase",
        "    end",
        "endmodule",
    ]
    out = os.path.join(RTL, "font_rom.v")
    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", out)


# ---------------------------------------------------------------------------
# 2. UI Static Text ROM (5 screens x 30 rows x 80 cols)
#    Screen groups: 0=PLAY, 1=START, 2=QUIZ, 3=OVER, 4=WIN
# ---------------------------------------------------------------------------
# "No moves" box over the board (state 23), max 32 characters per line, centered
STUCK_TEXT = [
    "NO BLOCK FITS ANYWHERE!",
    "",
    "R / SW9 / SHUF BUTTON = SHUFFLE",
    "H / SW8 / HAMR BUTTON = HAMMER",
    "USE ONE TO KEEP PLAYING!",
]

# Info cards shown when a new grade starts (state 19), max 52 characters per line, 16 lines
_CTA = "            CLICK / SPACE / BTNC TO CONTINUE"
INFO_TEXT = [
    [   # grade F (only from the PPEEM / SW6 rules card, state 25)
        "THE BASICS:",
        "",
        "DRAG A BLOCK FROM THE TRAY ONTO THE 8X8 BOARD.",
        "   GREEN GHOST = IT FITS.  RED GHOST = IT CANNOT.",
        "",
        "FILL A WHOLE ROW OR COLUMN TO CLEAR IT.",
        "   EVERY CELL YOU PLACE      = +1 POINT",
        "   LINES CLEARED AT ONCE (N) = +N X N X 10",
        "",
        "NO BLOCK FITS ANYWHERE = GAME OVER",
        "   (UNLESS A SHUFFLE OR HAMMER IS LEFT).",
        "",
        "150 POINTS = GRADE D, THEN C, B, A.",
        "   2000 POINTS = MEET THE PROFESSOR!",
        "",
        _CTA,
    ],
    [   # grade D
        "YOU REACHED 150 POINTS. FROM NOW ON:",
        "",
        "1. MOVE TIMER (20 S)",
        "   PLACE A BLOCK BEFORE THE TIMER RUNS OUT,",
        "   OR LOSE 20 POINTS. WATCH THE GREEN BAR.",
        "",
        "2. ICE",
        "   AFTER 5 MOVES, 3 BLOCKS FREEZE FOR 40 S.",
        "   A ROW OR COLUMN WITH ICE CANNOT CLEAR.",
        "   TIP: BUILD AROUND IT UNTIL IT MELTS.",
        "",
        "HELPERS: SHUFFLE (R / SW9)   HAMMER (H / SW8)",
        "   CLEAR 2 LINES AT ONCE  = +1 SHUFFLE",
        "   DEFUSE A BOMB          = +1 HAMMER   (MAX 3)",
        "",
        _CTA,
    ],
    [   # grade C
        "YOU REACHED 400 POINTS. FROM NOW ON:",
        "",
        "BOMB",
        "   A BOMB SITS ON THE BOARD AND COUNTS DOWN",
        "   BY 1 EVERY MOVE, STARTING AT 8.",
        "   CLEAR ITS ROW OR COLUMN TO DEFUSE IT: +50",
        "   AND +1 HAMMER.",
        "",
        "IF IT REACHES 0 IT EXPLODES:",
        "   ITS ROW AND COLUMN ARE DESTROYED,",
        "   THEN A LOGIC QUIZ APPEARS (15 S).",
        "   RIGHT: +30.  WRONG OR TOO LATE: DOWN 1 GRADE.",
        "",
        "NO ICE IN GRADE C. THE MOVE TIMER STAYS ON.",
        "",
        _CTA,
    ],
    [   # grade B
        "YOU REACHED 750 POINTS. FROM NOW ON:",
        "",
        "ICE + BOMB + MOVE TIMER, ALL TOGETHER.",
        "",
        "ICE: AFTER 5 MOVES, 3 BLOCKS FREEZE FOR 40 S.",
        "   A ROW OR COLUMN WITH ICE CANNOT CLEAR.",
        "",
        "BOMB: CLEAR ITS ROW OR COLUMN BEFORE IT",
        "   REACHES 0, OR ANSWER THE LOGIC QUIZ.",
        "",
        "TIP: DEFUSE THE BOMB FIRST -",
        "   ICE CAN BLOCK THE BOMB LINE.",
        "",
        "",
        "",
        _CTA,
    ],
    [   # grade A
        "YOU REACHED 1200 POINTS. THE LAST GRADE:",
        "",
        "NONSTOP BOMBS",
        "   A NEW BOMB APPEARS AS SOON AS THE LAST ENDS.",
        "",
        "BOARD ROTATION",
        "   EVERY 40 S THE BOARD TURNS 90 DEGREES.",
        "   THE FRAME FLASHES 3 S BEFORE IT TURNS.",
        "",
        "ICE AND THE MOVE TIMER STAY ON.",
        "",
        "REACH 2000 POINTS TO MEET THE PROFESSOR",
        "   AND GET YOUR A!",
        "",
        "",
        _CTA,
    ],
]


def gen_ui_text_rom():
    grids = [[[' ' for _ in range(80)] for _ in range(30)] for _ in range(5)]

    def put(scr, row, col, s):
        for i, ch in enumerate(s):
            if 0 <= row < 30 and 0 <= col + i < 80:
                grids[scr][row][col + i] = ch

    def center(scr, row, s):
        put(scr, row, (80 - len(s)) // 2, s)

    # ---- Screen 0: PLAY ----
    # Top journey bar: boxes at cc=43(F), 48(D), 53(C), 58(B), 63(A)
    put(0, 1, 43, "F")
    put(0, 1, 48, "D")
    put(0, 1, 53, "C")
    put(0, 1, 58, "B")
    put(0, 1, 63, "A")
    put(0, 1, 73, "PROF")

    # Left REPORT CARD panel (x=14..176 -> cc=2..21)
    put(0, 4, 3, "REPORT CARD")
    put(0, 5, 3, "GRADE:")
    put(0, 7, 3, "NEXT:")
    put(0, 9, 3, "MOVE:")
    put(0, 11, 3, "BOMB:")
    put(0, 13, 3, "ICE:")
    put(0, 15, 3, "ROT:")

    # Right CHEAT SHEET panel: legend + controls (x=464..626 -> icons x=470..494, text cc=63..77)
    put(0, 4, 60, "CHEAT SHEET")
    put(0, 5, 63, "ICE CELL")
    put(0, 6, 63, "BLOCKS CLEAR")
    put(0, 8, 63, "TIME BOMB")
    put(0, 9, 63, "0 = POP QUIZ!")
    put(0, 11, 63, "GREEN GHOST")
    put(0, 12, 63, "BLOCK FITS")
    put(0, 14, 63, "RED GHOST")
    put(0, 15, 63, "CANNOT FIT")
    put(0, 17, 60, "MOUSE: DRAG BLOCK")
    put(0, 18, 60, "KEYBD: WASD/SPC/1")
    put(0, 19, 60, "SW15-11: DEMO F-A")
    put(0, 22, 2,  "J5:")
    put(0, 28, 7,  "GOOSE")
    put(0, 28, 68, "PPEEM")
    put(0, 29, 65, "CLICK: RULES")

    # Tray labels (centered under slots at cc=26, 40, 54)
    put(0, 28, 23, "SLOT 1")
    put(0, 28, 37, "SLOT 2")
    put(0, 28, 51, "SLOT 3")

    # ---- Screen 1: START ----
    put(1, 4, 20, "CPE222")                  # exam cover header (left of the title)
    put(1, 5, 20, "FINAL")
    put(1, 6, 20, "PROJECT")
    put(1, 4, 58, "SCORE")                   # score box (drawn by renderer.v)
    put(1, 6, 60, "/ 2000")
    put(1, 26, 20, "NAME:")                  # NAME / ID lines (drawn by renderer.v)
    put(1, 26, 47, "ID:")
    center(1, 8,  "A GRADE-CLIMBING BLOCK PUZZLE")
    center(1, 10, "START GRADE:   (SW15-11)")
    center(1, 12, "F  >  D  >  C  >  B  >  A  >  PROF")
    put(1, 13, 21, "MOUSE DRAG : DRAG BLOCK TO BOARD")
    put(1, 14, 21, "USB KEYBD  : WASD/ARROWS SPACE 1-3")
    put(1, 15, 21, "BTN/SW1-3  : BACKUP MOVE AND TRAY")
    put(1, 16, 21, "SW[15:11]  : DEMO CHEAT F TO A")
    put(1, 17, 21, "SW9 / SW8  : SHUFFLE / HAMMER (R / H)")
    put(1, 18, 21, "SW7 / SW10 : AUTO PLAY / MUTE AUDIO")
    put(1, 19, 21, "CPU RESET  : RESTART GAME")
    center(1, 21, "CLICK / SPACE / BTNC TO PLAY!")
    center(1, 24, "USB J5: WAIT...  ")

    # ---- Screen 2: QUIZ ----
    put(2, 1, 66, "GRADE")
    center(2, 16, "YOUR ANSWER (SW3-SW0 / Z-V):     ")
    center(2, 18, "TIME LEFT:   S")
    center(2, 21, "CLICK / SPACE / BTNC TO SUBMIT")
    center(2, 23, "CORRECT: +30 | WRONG/TIME: DROP   TO  ")

    # ---- Screen 3: GAME OVER ----
    put(3, 13, 32, "FINAL GRADE:")  # grade letter at col 46 (renderer), circled in red pen
    center(3, 15, "FINAL SCORE:     ")
    center(3, 17, "SEE ME AFTER CLASS!")
    center(3, 19, "PRESS BTNC TO CONTINUE")
    put(3, 25, 22, "NEED A JOB")   # cardboard sign held by the jobless goose (renderer draws the sign)
    put(3, 26, 22, "HIRE ME :(")

    # ---- Screen 4: WIN ----
    center(4, 12, "CONGRATULATIONS!")
    center(4, 14, "YOU REACHED THE PROFESSOR")
    center(4, 16, "FINAL SCORE:     ")
    center(4, 18, "EXCELLENT WORK!")
    center(4, 20, "PRESS BTNC TO CONTINUE")

    # Emit rtl/ui_text_rom.mem (32768 entries for clean BRAM inference)
    #   0..11999      5 screens x 30 rows x 80 cols
    #   12000..12255  "no moves" box (state 23): 4 rows x 64 (32 cols used), see STUCK_TEXT
    #   16384..21503  info / rules cards for grades F, D, C, B, A (states 19 and 25): 16 rows x 64 (52 cols used),
    #                 see INFO_TEXT (F only in the rules card), padded to 32768
    rom = [0x20] * 32768
    for s in range(5):
        for r in range(30):
            for c in range(80):
                rom[s * 2400 + r * 80 + c] = ord(grids[s][r][c])
    for r, line in enumerate(STUCK_TEXT):
        assert len(line) <= 32, line
        line = line.center(32)
        for c, ch in enumerate(line):
            rom[12000 + r * 64 + c] = ord(ch)
    for g, card in enumerate(INFO_TEXT):
        assert len(card) <= 16
        for r, line in enumerate(card):
            assert len(line) <= 52, line
            for c, ch in enumerate(line):
                assert ch in GLYPHS_6X11, (ch, line)
                rom[16384 + g * 1024 + r * 64 + c] = ord(ch)
    out = os.path.join(RTL, "ui_text_rom.mem")
    with open(out, "w") as f:
        for v in rom:
            f.write("%02X\n" % v)
    total = len(rom)
    print("wrote", out, "entries=", total)


# ---------------------------------------------------------------------------
# 3. Pixel-art Sprite ROM (4-bit palette index, 0=transparent)
#    Palette indices (1..15):
#      1: #0D1226 Dark Outline / Charcoal
#      2: #1E2845 Deep Navy Suit / Dark Metal
#      3: #4A5A88 Slate Gray / Metal Highlight
#      4: #F5C89A Skin Peach
#      5: #E09F72 Skin Shade
#      6: #FFFFFF Pure White
#      7: #B8C8E0 Cool Silver / Glasses / Paper Shade
#      8: #FFCC22 Bright Gold / Tassel / Trophy / Spark
#      9: #CC8800 Deep Gold / Trophy Shade
#     10: #EE3344 Crimson Red / Tie / Bomb Danger / A+
#     11: #991122 Dark Red
#     12: #FF7722 Flame Orange
#     13: #77EEFF Ice Light Cyan
#     14: #33AAEE Ice Mid Blue
#     15: #33EE88 Emerald Accent
# ---------------------------------------------------------------------------
PALETTE_12BIT = {
    0:  (0, 0, 0),       # transparent
    1:  (1, 1, 2),       # dark outline
    2:  (2, 3, 5),       # dark suit / bomb body
    3:  (5, 6, 9),       # slate / bomb highlight
    4:  (15, 12, 9),     # skin light
    5:  (13, 9, 6),      # skin shade
    6:  (15, 15, 15),    # white
    7:  (11, 12, 14),    # silver
    8:  (15, 13, 2),     # gold bright
    9:  (12, 8, 0),      # gold shade
    10: (15, 3, 4),      # crimson red
    11: (9, 1, 2),       # dark red
    12: (15, 7, 2),      # orange flame
    13: (7, 14, 15),     # ice cyan
    14: (3, 10, 15),     # ice blue
    15: (3, 14, 8),      # emerald
    # Extended palette (16..31) for goose, ppeem portrait, and wooden club
    16: (15, 15, 13),    # goose cream white
    17: (12, 11, 9),     # goose warm grey-beige
    18: (14, 9, 3),      # goose beak/feet bright orange
    19: (12, 7, 2),      # goose beak/feet dark orange
    20: (6, 7, 9),       # ppeem suit blue-grey light
    21: (4, 5, 7),       # ppeem suit blue-grey shade
    22: (14, 10, 7),     # ppeem skin mid warm
    23: (11, 7, 5),      # ppeem skin deep shadow
    24: (9, 4, 3),       # ppeem lip / dark bronze shadow
    25: (3, 2, 2),       # ppeem dark brown-black hair & shades
    26: (10, 6, 3),      # wooden club light oak
    27: (7, 4, 1),       # wooden club dark oak
    28: (4, 2, 0),       # wooden club deep brown
    29: (1, 8, 5),       # deep emerald accent
    30: (8, 5, 3),       # warm brown bark/hair mid
    31: (8, 9, 10),      # cool medium silver-grey
}

CHAR_TO_IDX = {
    '.': 0,
    'K': 1,
    'N': 2,
    'S': 3,
    'P': 4,
    'p': 5,
    'W': 6,
    'L': 7,
    'G': 8,
    'g': 9,
    'R': 10,
    'r': 11,
    'O': 12,
    'C': 13,
    'B': 14,
    'E': 15,
}


def make_grid(w, h, art):
    assert len(art) == h, f"height {len(art)} != {h}"
    out = []
    for y, row in enumerate(art):
        assert len(row) == w, f"row {y} len {len(row)} != {w}"
        out.append([CHAR_TO_IDX[ch] for ch in row])
    return out


# Sprite 0: Professor 32x32 (for WIN screen, drawn 2x = 64x64 or 1x)
PROF_32 = [
    "................................",
    "...........KKKKKKKKKK...........",
    "........KKKNNNNNNNNNNKKK........",
    ".....KKKNNNNSSSSSSSSNNNNKKK.....",
    "...KKNNNNSSSSGGGGGGSSSSNNNNKK...",
    "..KNNNNNSSSSGGGGGGGGSSSSNNNNNK..",
    "...KKNNNNNNNNNNNNNNNNNNNNNNKK...",
    ".....KKKKKNNNNNNNNNNNNKKKKKG....",
    ".........KNNNNNNNNNNNNK....G....",
    ".........KPPPPPPPPPPPPK....G....",
    "........KPWWWWPPPPWWWWPK..GG....",
    "........KPWKKWPPPPWKKWPK..G.....",
    "........KPWWWWPPPPWWWWPK........",
    "........KPPPPPPPPPPPPPPK........",
    "........KPPWWWWWWWWWWPPK........",
    ".........KWWKKKKKKKKWWK.........",
    ".........KWWWWWWWWWWWWK.........",
    "..........KKWWWWWWWWKK..........",
    ".........KKKPRRRRRRPKKK.........",
    ".......KKNNNWWKKKKWWNNNKK.......",
    "......KNNNNNWWKRRKWWNNNNNK......",
    ".....KNNNNNNWWKRRKWWNNNNNNK.....",
    ".....KNNNNNNNNKRRKNNNNNNNNK.....",
    ".....KNNKPPKNNKRRKNNKNNNNNK.....",
    ".....KNNKPPKNNKRRKNNKWWWWWK.....",
    "......KK.KKKNNKRRKNNKWRRRWK.....",
    "..........KNNNNNNNNNKWRWRWK.....",
    "..........KNNNNNNNNNKWRRRWK.....",
    "..........KNNNNNNNNNKWRWRWK.....",
    "..........KNNNNNNNNNKWWWWWK.....",
    "..........KKKKKKKKKKKKKKKKK.....",
    "................................",
]

# Sprite 1: Mini Professor 24x24 (for Top Journey Bar)
PROF_24 = [
    "........................",
    ".......KKKKKKKKKK.......",
    "....KKKNNNNNNNNNNKKK....",
    "..KKNNNSSSSGGSSSSNNNKK..",
    ".KNNNNNNNNNNNNNNNNNNNNK.",
    "...KKKKKNNNNNNNNKKKKG...",
    ".......KNNNNNNNNK...G...",
    "......KPPPPPPPPPPK..G...",
    "......KPWWKPPKWWPK..G...",
    "......KPWWKPPKWWPK......",
    "......KPPPPPPPPPPK......",
    "......KPPWWWWWWPPK......",
    ".......KKWWWWWWKK.......",
    ".......KPRRRRRRPK.......",
    ".....KKNNWKKKKWNNKK.....",
    "....KNNNNWKRRKWNNNNK....",
    "....KNNNNNKRRKNNNNNK....",
    "....KNNNNNKRRKNNNNNK....",
    ".....KKNNNKRRKNNNKK.....",
    "......KNNNNNNNNNNK......",
    "......KNNNNNNNNNNK......",
    "......KNNNNNNNNNNK......",
    "......KKKKKKKKKKKK......",
    "........................",
]

# Sprite 2: "POP QUIZ" alarm clock 24x24 (was a bomb). Red rim, two bells, white face:
# the renderer draws the countdown digit in ink on the face (sprite x 8..15, y 7..22).
BOMB_24 = [
    "........................",
    "..........KKKK..........",
    "...KKKK....KK....KKKK...",
    "..KWLLLK...KK...KWLLLK..",
    "..KLLLLKKKKKKKKKKLLLLK..",
    "..KLLLKKRRRRRRRRKKLLLK..",
    "..KLLKKORRKKKKRRRKKLLK..",
    "...KKRORKKWSSWKKRRRKK...",
    "...KKOKKWWWWWWWWKKRKK...",
    "...KRRKWWWWWWWWWWKRRK...",
    "..KROKWWWWWWWWWWWWKRRK..",
    "..KRRKWWWWWWWWWWWWKRrK..",
    "..KRKWWWWWWWWWWWWWWKrK..",
    "..KRKWSWWWWWWWWWWSWKrK..",
    "..KRKWSWWWWWWWWWWSWKrK..",
    "..KRKWWWWWWWWWWWWWWKrK..",
    "..KRRKWWWWWWWWWWWWKrrK..",
    "..KRRKWWWWWWWWWWWWKrrK..",
    "...KRRKWWWWWWWWWWKrrK...",
    "...KKRKKWWWWWWWWKKrKK...",
    "....KRRRKKWSSWKKrrrK....",
    ".....KKRRRKKKKrrrKK.....",
    "....K.KKRrrrrrrrKK.K....",
    "...KK...KKKKKKKK...KK...",
]

# Sprite 3: Trophy 24x24 (for Score header & WIN)
TROPHY_24 = [
    "........................",
    ".....KKKKKKKKKKKKKK.....",
    "....KGGGGGGGGGGGGGGK....",
    "..KKKGGWWGGGGGGGGGGKKK..",
    ".KGGKGGWGGGGGGGGGGGKGGK.",
    ".KGK.KGGGGGGGGGGGGK.KGK.",
    ".KGK.KGGWGGGGGGGGgK.KGK.",
    "..KK.KGGGGGGGGGGGgK.KK..",
    "...KKKGGGGGGGGGGggKKK...",
    ".....KKGGGGGGGGggKK.....",
    "......KKGGGGGGggKK......",
    ".......KKGGGGggKK.......",
    "........KKGGggKK........",
    ".........KKggKK.........",
    "..........KggK..........",
    "..........KggK..........",
    ".........KGGGGK.........",
    "........KGGGGGGK........",
    "......KKGGGGGGGGKK......",
    ".....KNNNNNNNNNNNNK.....",
    ".....KNNGGGGGGGGNNK.....",
    ".....KKKKKKKKKKKKKK.....",
    "........................",
    "........................",
]

# Sprite 4: Ice Crystal 16x16
ICE_16 = [
    "................",
    ".......WW.......",
    "..W....CC....W..",
    "..CW..WCCW..WC..",
    "...CW.BCCB.WC...",
    "....CWCCCCWC....",
    ".WW..CCCCCC..WW.",
    "WCCCCCCCCCCCCCCW",
    "WCCCCCCCCCCCCCCW",
    ".WW..CCCCCC..WW.",
    "....CWCCCCWC....",
    "...CW.BCCB.WC...",
    "..CW..WCCW..WC..",
    "..W....CC....W..",
    ".......WW.......",
    "................",
]

# Sprite 5: Exploded Bomb / Blast 24x24 (for Quiz modal header)
BLAST_24 = [
    "........................",
    "....G......R......G.....",
    ".....O....RWR....O......",
    "..G...O...ROR...O...G...",
    "...OO..O.ROOOR.O..OO....",
    "....ROOOROOOOOROOOR.....",
    "..RRROOOOWWWWOOOOORRR...",
    "...ROOOOWWWWWWWOOOOR....",
    "....ROOWWWWWWWWWWOOR....",
    ".RRROOOWWWWWWWWWWOORRR..",
    "....ROOWWWWWWWWWWOOR....",
    "...ROOOOWWWWWWWOOOOR....",
    "..RRROOOOWWWWOOOOORRR...",
    "....ROOOROOOOOROOOR.....",
    "...OO..O.ROOOR.O..OO....",
    "..G...O...ROR...O...G...",
    ".....O....RWR....O......",
    "....G......R......G.....",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
]


# Sprite 6: Goose 32x32 (exact pixel-art from image_source/goose.jpg)
def build_goose32():
    from PIL import Image
    path = os.path.join(IMG_SRC, "goose.jpg")
    im = Image.open(path).convert("RGB")
    grid = [[0 for _ in range(32)] for _ in range(32)]
    # 23x23 source cells centered at col +5, row +5 inside 32x32
    # Allowed goose palette indices: 1(dark), 16(cream), 17(beige), 18(orange), 19(dark orange)
    cands = [1, 16, 17, 18, 19]
    for gy in range(23):
        for gx in range(23):
            r, g, b = im.getpixel((int((gx + 0.5) * im.width / 23.0), int((gy + 0.5) * im.height / 23.0)))
            # Strip teal/green background & ground shadow strip
            if g > r + 25 and g > 90:
                idx = 0
            else:
                best = 1
                best_d = 10**9
                for ci in cands:
                    pr, pg, pb = PALETTE_12BIT[ci]
                    d = (r - pr * 17) ** 2 + (g - pg * 17) ** 2 + (b - pb * 17) ** 2
                    if d < best_d:
                        best_d = d
                        best = ci
                idx = best
            grid[gy + 5][gx + 5] = idx
    return grid


# Sprite 7: Cartoon Wooden Club 32x32 ("ไม้กระบอง" oriented top-left -> bottom-right grip)
def build_club32():
    # Use CHAR_TO_IDX extended chars: . transparent, K outline(1),
    # A=26(light wood), B=27(mid wood), C=28(dark wood), L=7(silver band), S=3(slate)
    grid = [[0 for _ in range(32)] for _ in range(32)]
    import math
    for y in range(32):
        for x in range(32):
            # Parameter t along diagonal axis from (7,7) to (26,26)
            u = (x + y) / 2.0
            d = abs(x - y) / math.sqrt(2.0)
            if 4.0 <= u <= 27.5:
                # Width swells at head (u=7..14) and tapers cleanly to handle (u=17..26), knob at u=26.5
                if u < 6.0:
                    w = 2.0 + (u - 4.0) * 2.2
                elif u < 14.5:
                    w = 6.2 - (u - 8.5) ** 2 * 0.08
                elif u < 24.5:
                    w = max(2.2, 4.8 - (u - 14.5) * 0.25)
                else:
                    w = 3.2 - (u - 25.5) * 0.6
                if d <= w + 1.1:
                    if d > w - 0.1 or u < 4.8 or u > 26.8:
                        grid[y][x] = 1
                    elif 14.5 <= u <= 16.5:
                        # Iron collar band
                        grid[y][x] = 7 if (y - x) < 1 else 3
                    else:
                        # Wood shading: top-right highlight (y < x) -> 26, mid -> 27, shadow -> 28
                        if (x - y) >= 2:
                            grid[y][x] = 26
                        elif (y - x) >= 2:
                            grid[y][x] = 28
                        else:
                            grid[y][x] = 27
    # Add two chunky rivets/studs on the club head
    for sy, sx in ((7, 10), (10, 7), (10, 13)):
        grid[sy][sx] = 7
        grid[sy + 1][sx + 1] = 3
    return grid


# Sprite 8: PPeem 64x64 pixel-art portrait from image_source/ppeem.jpg
def build_ppeem64():
    from PIL import Image, ImageEnhance
    path = os.path.join(IMG_SRC, "ppeem.jpg")
    im = Image.open(path).convert("RGB")
    # Crop tightly around upper torso, hand & head (exclude excess sky above hair)
    w0, h0 = im.size
    crop_box = (0, int(h0 * 0.06), w0, int(h0 * 0.06) + w0)
    if crop_box[3] > h0:
        crop_box = (0, h0 - w0, w0, h0)
    im_raw = im.crop(crop_box).resize((64, 64), Image.Resampling.LANCZOS)

    # Identify light blue-grey sky background by BFS floodfill from top/side borders BEFORE enhancement
    bg = [[False] * 64 for _ in range(64)]
    q = deque()
    for x in range(64):
        q.append((x, 0))
    for y in range(64):
        q.append((0, y))
        q.append((63, y))
    while q:
        cx, cy = q.popleft()
        if cx < 0 or cx >= 64 or cy < 0 or cy >= 64 or bg[cy][cx]:
            continue
        r, g, b = im_raw.getpixel((cx, cy))
        # Background sky/wall is bright cool-neutral (~200, 217, 231): b >= r, min > 140
        if min(r, g, b) > 140 and (max(r, g, b) - min(r, g, b)) < 55 and b >= r - 2:
            bg[cy][cx] = True
            for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                q.append((nx, ny))

    im = ImageEnhance.Contrast(im_raw).enhance(1.18)
    im = ImageEnhance.Color(im).enhance(1.15)

    # Allowed rich portrait palette indices
    cands = [1, 2, 3, 4, 5, 6, 7, 20, 21, 22, 23, 24, 25, 30, 31]
    grid = [[0] * 64 for _ in range(64)]
    for y in range(64):
        for x in range(64):
            if bg[y][x]:
                grid[y][x] = 0
                continue
            r, g, b = im.getpixel((x, y))
            best = 1
            best_d = 10**9
            for ci in cands:
                pr, pg, pb = PALETTE_12BIT[ci]
                # Weight luminance slightly stronger for crisp facial features
                dr = (r - pr * 17)
                dg = (g - pg * 17)
                db = (b - pb * 17)
                d = dr * dr * 3 + dg * dg * 4 + db * db * 2
                if d < best_d:
                    best_d = d
                    best = ci
            grid[y][x] = best

    # Clean 1px dark charcoal outline around silhouette against background for crisp VGA contrast
    raw = [row[:] for row in grid]
    for y in range(64):
        for x in range(64):
            if raw[y][x] == 0:
                touch = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < 64 and 0 <= ny < 64 and raw[ny][nx] != 0:
                        touch = True
                        break
                if touch:
                    grid[y][x] = 1
    return grid


def build_grad32(goose):
    """WIN: the goose graduates - mortarboard + tassel, navy gown, diploma scroll."""
    g = [row[:] for row in goose]
    for y in range(16, 23):
        for x in range(32):
            if g[y][x] == 16: g[y][x] = 2      # gown
            elif g[y][x] == 17: g[y][x] = 3
    for x in range(17, 22): g[3][x] = 1          # mortarboard
    g[4][14] = 1; g[4][24] = 1
    for x in range(15, 24): g[4][x] = 21
    g[4][19] = 8                                 # gold button
    for x in range(16, 23): g[5][x] = 1
    for x in range(17, 22): g[6][x] = 1
    for y in (5, 6, 7): g[y][24] = 8             # tassel
    g[8][24] = 8; g[8][25] = 8
    for x in range(21, 27): g[17][x] = 1; g[19][x] = 1   # diploma scroll
    g[18][20] = 1; g[18][27] = 1
    for x in range(21, 27): g[18][x] = 6
    g[18][23] = 10; g[18][24] = 10
    return g


def build_jobless32(goose):
    """GAME OVER: the goose lost the job - rain cloud, a tear, carrying a cardboard box."""
    g = [row[:] for row in goose]
    for x in range(17, 21): g[1][x] = 31         # rain cloud
    for x in range(15, 24): g[2][x] = 31
    for x in range(14, 25): g[3][x] = 31
    for x in range(15, 24): g[4][x] = 20
    for y in (5, 6): g[y][16] = 14; g[y][22] = 14
    g[10][19] = 14; g[11][19] = 14               # tear
    g[13][25] = 15; g[14][24] = 15; g[14][26] = 15   # plant in the box
    g[15][25] = 29; g[16][25] = 29
    g[15][21] = 6; g[16][21] = 7; g[15][22] = 6; g[16][22] = 6   # papers
    g[14][21] = 1; g[14][22] = 1
    for x in range(18, 30): g[17][x] = 1; g[25][x] = 1           # box
    for y in range(18, 25):
        g[y][18] = 1; g[y][29] = 1
        for x in range(19, 29): g[y][x] = 22 if y == 18 else 26
    for x in range(22, 26): g[21][x] = 24
    return g


def gen_sprite_rom():
    goose32 = build_goose32()
    club32  = build_club32()
    ppeem64 = build_ppeem64()
    entries = [
        ("prof32",   0x0000, 32, 32, make_grid(32, 32, PROF_32)),   # 0x0000..0x03FF
        ("prof24",   0x0400, 24, 24, make_grid(24, 24, PROF_24)),   # 0x0400..0x063F
        ("bomb24",   0x0640, 24, 24, make_grid(24, 24, BOMB_24)),   # 0x0640..0x087F
        ("trophy24", 0x0880, 24, 24, make_grid(24, 24, TROPHY_24)), # 0x0880..0x0AAF
        ("ice16",    0x0AC0, 16, 16, make_grid(16, 16, ICE_16)),    # 0x0AC0..0x0BBF
        ("blast24",  0x0BC0, 24, 24, make_grid(24, 24, BLAST_24)),  # 0x0BC0..0x0DFF
        ("goose32",  0x1000, 32, 32, goose32),                      # 0x1000..0x13FF
        ("club32",   0x1400, 32, 32, club32),                       # 0x1400..0x17FF
        ("grad32",   0x1800, 32, 32, build_grad32(goose32)),        # 0x1800..0x1BFF (WIN)
        ("jobless32",0x1C00, 32, 32, build_jobless32(goose32)),     # 0x1C00..0x1FFF (GAME OVER)
        ("ppeem64",  0x2000, 64, 64, ppeem64),                      # 0x2000..0x2FFF
    ]
    data = [0] * 16384
    offsets = {}
    for name, base, w, h, grid in entries:
        offsets[name] = (hex(base), w, h)
        addr = base
        for row in grid:
            for val in row:
                data[addr] = val
                addr += 1
    print("sprite offsets:", offsets)
    out = os.path.join(RTL, "sprite_rom.mem")
    with open(out, "w") as f:
        for v in data:
            f.write("%02X\n" % v)
    print("wrote", out, "entries=", len(data))
    return [(n, w, h, g) for (n, _, w, h, g) in entries]


def gen_preview(sprites):
    try:
        from PIL import Image
    except ImportError:
        return
    # Row 1: first 6 original sprites 4x; Row 2: goose32 4x, club32 4x, ppeem64 3x
    img = Image.new("RGB", (1000, 400), (24, 36, 77))
    x_off = 16
    for name, w, h, grid in sprites[:6]:
        for y in range(h):
            for x in range(w):
                idx = grid[y][x]
                if idx != 0:
                    r, g, b = PALETTE_12BIT[idx]
                    col = (r * 17, g * 17, b * 17)
                    for dy in range(4):
                        for dx in range(4):
                            img.putpixel((x_off + x * 4 + dx, 16 + y * 4 + dy), col)
        x_off += w * 4 + 16
    x_off = 16
    for name, w, h, grid in sprites[6:]:
        scale = 4 if w <= 32 else 3
        for y in range(h):
            for x in range(w):
                idx = grid[y][x]
                if idx != 0:
                    r, g, b = PALETTE_12BIT[idx]
                    col = (r * 17, g * 17, b * 17)
                    for dy in range(scale):
                        for dx in range(scale):
                            img.putpixel((x_off + x * scale + dx, 176 + y * scale + dy), col)
        x_off += w * scale + 24
    out = os.path.join(SIM, "assets_preview.png")
    img.save(out)
    print("wrote", out)


if __name__ == "__main__":
    gen_font_rom()
    gen_ui_text_rom()
    sprites = gen_sprite_rom()
    gen_preview(sprites)
