# STATE.md

> Branch `feature/exam-theme` (2026-12-06, on top of `feature/helpers-autoplay`): new "exam paper / report card" look (renderer.v + ui_text_rom only, no gameplay or hit-box change), line-clear score slip, move-timer bar blinks red at <= 5 s.
> Verified this session: Icarus 26/26 tb PASS, Verilator simulator + Icarus frame dumps reviewed for every screen.
> NOT VERIFIED: Vivado timing/LUTs for the new renderer and the real monitor colors.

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
