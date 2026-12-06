# STATE.md

> Branch `feature/exam-theme` (2026-12-06, on top of `feature/helpers-autoplay`), 14 commits, one per feature (later ones build on earlier ones, so revert newest-first):
>   115beab exam-paper theme, 383cf52 modern blue-grey desk + desk props, 2c6e79f student walker / mascot reactions / star stickers / teacher comments,
>   43467d3 note slap / GAME OVER grading animation / page slides, 1efa0d4 best score + NEW RECORD!, f2aa04b school chime + pencil scratch (audio_sfx, top.v),
>   4cb481b bomb drawn as a "POP QUIZ" alarm clock (sprite_rom + CHEAT SHEET text), 5459c99 grading animation shortened to 1.4 s,
>   59ec6f6 slide values registered once per line + simpler note slap (keeps the new logic off the pixel path), ac10ad3 docs,
>   2f03fe7 student drawn 2x + GAME OVER / WIN slide in, 528dc2d CHEAT SHEET "TIME BOMB", d799531 docs,
>   then SHUF / HAMR buttons moved 5 px down with centred labels (renderer.v + the two button hit boxes in game_ctrl.v).
>   No game rule or state machine change; the only hit box change is the SHUF / HAMR buttons (x 24..91 / 96..163, y 289..312).
> Verified this session: Icarus 26/26 tb PASS after every commit, Icarus frame dumps of every new effect, Verilator simulator screenshots.
> Yosys estimate, renderer only (vs 383cf52): generic LUT6 depth 33 -> 33 levels, ~8.5k -> ~9.8k LUTs, 69 -> 341 FFs; synth_xilinx: 12 RAMB18 (unchanged), 1 DSP48 (walker multiply, registered).
> NOT VERIFIED: Vivado timing/LUTs (renderer grew; new registers for the walker, slides, slap, grading, best score), the real monitor colors, the new sounds on a speaker.
> NEXT STEP: Vivado 2-phase build, check WNS >= 0 / 0 latches / BRAM count, flash, look at the monitor and listen to the place / grade-up sounds.

> Branch `feature/helpers-autoplay` (2026-12-06): SHUFFLE/HAMMER helpers, S_STUCK prompt, grade info cards, Ice 2, SW7 auto play.
> Verified this session: Icarus 26/26 tb PASS (24 old + `tb_helpers`, `tb_ice2`), Verilator simulator screenshots.
> NOT VERIFIED: Vivado synthesis/implementation (timing, latches, BRAM) and the real board.
> NEXT STEP (branch): run the 2-phase Vivado build, check WNS >= 0 and 0 latches, flash, try SW7/SW8/SW9 + R/H.

- Updated: 2026-12-04 (`ps2_hid` Digilent RX/TX alignment, BAT 1.5s, no-timeout-KBD-lock, `J5:` live debug telemetry)
- Phase: BUILT & SIM-VERIFIED (`build/top.bit` ready; waiting for board reconnect to flash)
- Last completed:
  - Fixed `rtl/ps2_hid.v` latent hardware edge cases: unconditional start-edge RX trigger (`clk_fall`), `L_TX_ACK_RISE` waits for bus idle (`c_clean && d_clean`), extended `BAT_TIMEOUT` to `1.5 s`, removed false `DEV_KBD` lock on `0xF2` timeout, added alternating `0xFF`-skip (`0xF2 -> 0xF4` fallback), immediate 1st-packet passive mouse promotion, and live `J5: Ws:XX CDn` debug telemetry (`renderer.v` + `top.v`).
  - Verification THIS session: `scripts/run_xsim_tests.ps1` -> **24/24 PASS** (`tb_ps2_hid` 4 tests PASS, `tb_game_full`, `tb_renderer`, `tb_top` PASS); Vivado 2024.2 2-phase build -> `0` errors, `0` critical warnings, `0` latches (`7909` LUTs, `1459` FFs), `WNS = +10.275 ns`, `TNS = 0.000 ns`, `WHS = +0.042 ns`; `build/top.bit` generated.
  - Note: `scripts/program.tcl` failed at `No matching targets found on connected servers: localhost` because the board is currently disconnected/powered off.
- NEXT STEP: Reconnect/power on Nexys A7-100T (`SW16` ON, USB `J6` plugged in) and run `scripts/program.tcl` to flash `build/top.bit`, then check `J5:` status on VGA monitor.
- In-progress: none
- Failing tests: none
- Blockers: Nexys A7-100T hardware target not currently connected (`localhost:3121` saw 0 targets)
- Last flash-ready tag: flash-m11 (`v3.0.1`)
- Hardware output check: Re-flashing updated `build/top.bit` + on-monitor VGA / live USB mouse NOT VERIFIED yet (awaiting board reconnect).
