// Unified PS/2 Mouse & Keyboard Host Controller for Nexys A7 USB-HID PIC24 bridge.
// Supports Boot-HID USB mice (drag-and-drop) and USB keyboards (WASD/Arrows/Space/1-3/Q/E/Z-V)
// sharing PS2_CLK (F4) and PS2_DATA (B2) with automatic 0xFF/0xF2/0xF4 detection & hot-plug.
module ps2_hid #(
    parameter LISTEN_CYCLES  = 6250000,  // 250 ms passive listen on startup at 25 MHz
    parameter INHIBIT_CYCLES = 2750,     // 110 us clock inhibit (>= 100 us spec)
    parameter RTS_CYCLES     = 550,      // 22 us start-bit hold before clock release
    parameter REL_SETTLE     = 25,       // ~1.0 us pull-up settle (25 MHz -> matches Digilent 63@100MHz)
    parameter CMD_TIMEOUT    = 12500000, // 500 ms max wait for command ACK / BAT
    parameter ID_WAIT        = 1500000,  // 60 ms window to receive 2nd ID byte (0x00 / 0x83)
    parameter BAT_TIMEOUT    = 37500000, // 1.5 s max wait for USB mouse BAT (0xAA) after 0xFF
    parameter BIT_TIMEOUT    = 250000,   // 10 ms mid-frame / mid-packet timeout resync
    parameter RETRY_CYCLES   = 25000000  // 1.0 s idle retry interval when no device yet
)(
    input  wire clk,
    input  wire rst_n,
    inout  wire ps2_clk,
    inout  wire ps2_data,
    // Device status
    output reg  [1:0] dev_mode,   // 0=none/detecting, 1=mouse, 2=keyboard
    output wire mouse_active,
    output wire kbd_active,
    output reg  rx_activity,      // 1-clk pulse on every valid PS/2 byte received
    output wire [3:0] dbg_mgr_st,
    output reg  [7:0] dbg_last_rx,
    output reg  [3:0] dbg_rx_cnt,
    output wire [1:0] dbg_lines,
    // Mouse outputs (640x480 screen coordinates)
    output reg  [9:0] mouse_x,
    output reg  [9:0] mouse_y,
    output reg  btn_left,
    output reg  btn_right,
    output reg  left_press,
    output reg  left_release,
    output reg  right_press,
    // Keyboard 1-clk action pulses
    output reg  kbd_up,
    output reg  kbd_down,
    output reg  kbd_left,
    output reg  kbd_right,
    output reg  kbd_confirm,      // Space / Enter
    output reg  kbd_slot_set,     // Keys 1/2/3 -> kbd_slot_val
    output reg  [1:0] kbd_slot_val,
    output reg  kbd_cycle_slot,   // Q / E / Tab
    output reg  [3:0] kbd_quiz_toggle, // Z/X/C/V -> toggle quiz answer bits [3:0]
    output reg  kbd_shuffle,      // R -> SHUFFLE helper
    output reg  kbd_hammer        // H -> HAMMER helper
);
    localparam [1:0] DEV_NONE = 2'd0, DEV_MOUSE = 2'd1, DEV_KBD = 2'd2;

    assign mouse_active = (dev_mode == DEV_MOUSE);
    assign kbd_active   = (dev_mode == DEV_KBD);

    // Open-drain bidirectional line drivers
    reg ps2_clk_oe;
    reg ps2_data_oe;
    assign ps2_clk  = ps2_clk_oe  ? 1'b0 : 1'bz;
    assign ps2_data = ps2_data_oe ? 1'b0 : 1'bz;

    // 2-FF synchronizer + 8-cycle stability debounce (matching Digilent Ps2Interface)
    reg [1:0] c_sync, d_sync;
    reg c_inter, d_inter;
    reg [2:0] c_cnt, d_cnt;
    reg c_clean, d_clean, c_prev;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            c_sync  <= 2'b11; d_sync  <= 2'b11;
            c_inter <= 1'b1;  d_inter <= 1'b1;
            c_cnt   <= 3'd0;  d_cnt   <= 3'd0;
            c_clean <= 1'b1;  d_clean <= 1'b1;
            c_prev  <= 1'b1;
        end else begin
            c_sync <= {c_sync[0], ps2_clk};
            d_sync <= {d_sync[0], ps2_data};

            if (c_sync[1] != c_inter) begin
                c_inter <= c_sync[1];
                c_cnt   <= 3'd0;
            end else if (c_cnt == 3'd3) begin
                c_clean <= c_inter;
            end else begin
                c_cnt <= c_cnt + 3'd1;
            end

            if (d_sync[1] != d_inter) begin
                d_inter <= d_sync[1];
                d_cnt   <= 3'd0;
            end else if (d_cnt == 3'd3) begin
                d_clean <= d_inter;
            end else begin
                d_cnt <= d_cnt + 3'd1;
            end

            c_prev <= c_clean;
        end
    end

    wire clk_fall = c_prev && !c_clean;
    wire clk_rise = !c_prev && c_clean;
    assign dbg_lines = {c_clean, d_clean};

    // -----------------------------------------------------------------------
    // Low-level PS/2 Byte Transceiver (RX always idle-ready; TX 11-clk framed)
    // -----------------------------------------------------------------------
    localparam [3:0] L_IDLE        = 4'd0,
                     L_RX_BITS     = 4'd1,
                     L_TX_INHIBIT  = 4'd2,
                     L_TX_RTS      = 4'd3,
                     L_TX_REL_CLK  = 4'd4,
                     L_TX_WAIT_CLK = 4'd5,
                     L_TX_HIGH     = 4'd6,
                     L_TX_LOW      = 4'd7,
                     L_TX_ACK_FALL = 4'd8,
                     L_TX_ACK_RISE = 4'd9;

    reg [3:0]  ll_st;
    reg [23:0] ll_timer;
    reg [3:0]  ll_bit;
    reg [9:0]  ll_tx_shift; // {stop(1), parity, data[7:0]}
    reg        ll_rx_start;
    reg [7:0]  ll_rx_data;
    reg        ll_rx_par;
    reg        tx_req;
    reg [7:0]  tx_cmd;
    reg        tx_done;
    reg        tx_ok;
    reg        rx_valid;
    reg [7:0]  rx_byte;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ll_st       <= L_IDLE;
            ll_timer    <= 24'd0;
            ll_bit      <= 4'd0;
            ll_tx_shift <= 10'd0;
            ll_rx_start <= 1'b1;
            ll_rx_data  <= 8'd0;
            ll_rx_par   <= 1'b0;
            ps2_clk_oe  <= 1'b0;
            ps2_data_oe <= 1'b0;
            tx_done     <= 1'b0;
            tx_ok       <= 1'b0;
            rx_valid    <= 1'b0;
            rx_byte     <= 8'd0;
            rx_activity <= 1'b0;
        end else begin
            tx_done     <= 1'b0;
            rx_valid    <= 1'b0;
            rx_activity <= 1'b0;

            case (ll_st)
                L_IDLE: begin
                    ps2_clk_oe  <= 1'b0;
                    ps2_data_oe <= 1'b0;
                    ll_bit      <= 4'd0;
                    if (clk_fall) begin
                        // Start bit (bit 0) on falling PS2_CLK (unconditional like Digilent Ps2Interface)
                        ll_rx_start <= d_clean;
                        ll_bit      <= 4'd1;
                        ll_timer    <= BIT_TIMEOUT[23:0];
                        ll_st       <= L_RX_BITS;
                    end else if (tx_req) begin
                        // Begin host-to-device TX
                        ps2_clk_oe  <= 1'b1;
                        ll_tx_shift <= {1'b1, ~(^tx_cmd), tx_cmd};
                        ll_timer    <= INHIBIT_CYCLES[23:0];
                        ll_st       <= L_TX_INHIBIT;
                    end
                end

                L_RX_BITS: begin
                    if (clk_fall) begin
                        ll_timer <= BIT_TIMEOUT[23:0];
                        if (ll_bit <= 4'd8) begin
                            ll_rx_data <= {d_clean, ll_rx_data[7:1]};
                            ll_bit     <= ll_bit + 4'd1;
                        end else if (ll_bit == 4'd9) begin
                            ll_rx_par <= d_clean;
                            ll_bit    <= 4'd10;
                        end else begin
                            // Stop bit: verify start==0, stop==1, and odd parity
                            if (ll_rx_start == 1'b0 && d_clean == 1'b1 && (ll_rx_par == ~(^ll_rx_data))) begin
                                rx_valid    <= 1'b1;
                                rx_byte     <= ll_rx_data;
                                rx_activity <= 1'b1;
                            end
                            ll_bit <= 4'd0;
                            ll_st  <= L_IDLE;
                        end
                    end else if (ll_timer == 24'd0) begin
                        ll_bit <= 4'd0;
                        ll_st  <= L_IDLE;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_INHIBIT: begin
                    ps2_clk_oe <= 1'b1;
                    if (ll_timer == 24'd0) begin
                        ps2_data_oe <= 1'b1; // Start bit = 0 while CLK stays low
                        ll_timer    <= RTS_CYCLES[23:0];
                        ll_st       <= L_TX_RTS;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_RTS: begin
                    ps2_clk_oe  <= 1'b1;
                    ps2_data_oe <= 1'b1;
                    if (ll_timer == 24'd0) begin
                        ps2_clk_oe <= 1'b0; // Release CLK; keep Start=0
                        ll_timer   <= REL_SETTLE[23:0];
                        ll_st      <= L_TX_REL_CLK;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_REL_CLK: begin
                    ps2_clk_oe  <= 1'b0;
                    ps2_data_oe <= 1'b1;
                    if (ll_timer == 24'd0) begin
                        ll_timer <= CMD_TIMEOUT[23:0];
                        ll_st    <= L_TX_WAIT_CLK;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_WAIT_CLK: begin
                    ps2_data_oe <= 1'b1; // Keep Start bit 0 until CLK is settled high
                    if (c_clean == 1'b1) begin
                        ll_bit <= 4'd0;
                        ll_st  <= L_TX_HIGH;
                    end else if (ll_timer == 24'd0) begin
                        ps2_data_oe <= 1'b0;
                        tx_done     <= 1'b1;
                        tx_ok       <= 1'b0;
                        ll_st       <= L_IDLE;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_HIGH: begin
                    if (clk_fall) begin
                        ll_timer <= BIT_TIMEOUT[23:0];
                        // Drive current TX bit during CLK low (D0..D7, Parity, Stop=1)
                        ps2_data_oe <= ~ll_tx_shift[0];
                        ll_tx_shift <= {1'b1, ll_tx_shift[9:1]};
                        ll_st       <= L_TX_LOW;
                    end else if (ll_timer == 24'd0) begin
                        ps2_data_oe <= 1'b0;
                        tx_done     <= 1'b1;
                        tx_ok       <= 1'b0;
                        ll_st       <= L_IDLE;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_LOW: begin
                    if (clk_rise) begin
                        ll_timer <= BIT_TIMEOUT[23:0];
                        if (ll_bit == 4'd9) begin
                            // Stop bit sampled by device; release DATA for device ACK
                            ps2_data_oe <= 1'b0;
                            ll_st       <= L_TX_ACK_FALL;
                        end else begin
                            ll_bit <= ll_bit + 4'd1;
                            ll_st  <= L_TX_HIGH;
                        end
                    end else if (ll_timer == 24'd0) begin
                        ps2_data_oe <= 1'b0;
                        tx_done     <= 1'b1;
                        tx_ok       <= 1'b0;
                        ll_st       <= L_IDLE;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_ACK_FALL: begin
                    ps2_data_oe <= 1'b0;
                    if (clk_fall) begin
                        ll_timer <= BIT_TIMEOUT[23:0];
                        tx_ok    <= (d_clean == 1'b0);
                        ll_st    <= L_TX_ACK_RISE;
                    end else if (ll_timer == 24'd0) begin
                        tx_done <= 1'b1;
                        tx_ok   <= 1'b0;
                        ll_st   <= L_IDLE;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                L_TX_ACK_RISE: begin
                    ps2_data_oe <= 1'b0;
                    if ((c_clean && d_clean) || ll_timer == 24'd0) begin
                        tx_done <= 1'b1;
                        ll_st   <= L_IDLE;
                    end else begin
                        ll_timer <= ll_timer - 24'd1;
                    end
                end

                default: ll_st <= L_IDLE;
            endcase
        end
    end

    // -----------------------------------------------------------------------
    // High-Level HID Manager (Auto-Detect Mouse vs Keyboard + Init + Parser)
    // -----------------------------------------------------------------------
    localparam [3:0] M_LISTEN      = 4'd0,
                     M_SEND_FF     = 4'd1,
                     M_WAIT_FF_ACK = 4'd2,
                     M_WAIT_BAT    = 4'd3,
                     M_WAIT_BAT_ID = 4'd4,
                     M_SEND_F2     = 4'd5,
                     M_WAIT_F2_ACK = 4'd6,
                     M_WAIT_F2_ID0 = 4'd7,
                     M_WAIT_F2_ID1 = 4'd8,
                     M_SEND_F4     = 4'd9,
                     M_WAIT_F4_ACK = 4'd10,
                     M_ACTIVE      = 4'd11;

    reg [3:0]  mgr_st;
    reg [25:0] mgr_timer;
    reg        skip_ff_next;
    reg [1:0]  pkt_idx;
    reg [7:0]  pkt_b0, pkt_b1;
    reg [23:0] pkt_timer;
    reg        is_break;
    reg        is_ext;
    reg        confirm_held;
    reg [3:0]  quiz_held;
    reg [1:0] help_held;   // R / H held (ignore typematic repeat)
    reg [21:0] quiet_cnt;

    assign dbg_mgr_st = mgr_st;

    wire signed [10:0] dx_ext = {{2{pkt_b0[4]}}, pkt_b0[4], pkt_b1};
    wire signed [10:0] dy_ext = {{2{pkt_b0[5]}}, pkt_b0[5], rx_byte};
    wire signed [10:0] next_x = $signed({1'b0, mouse_x}) + dx_ext;
    wire signed [10:0] next_y = $signed({1'b0, mouse_y}) - dy_ext;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mgr_st          <= M_LISTEN;
            mgr_timer       <= LISTEN_CYCLES[25:0];
            skip_ff_next    <= 1'b0;
            tx_req          <= 1'b0;
            tx_cmd          <= 8'hFF;
            dev_mode        <= DEV_NONE;
            dbg_last_rx     <= 8'd0;
            dbg_rx_cnt      <= 4'd0;
            pkt_idx         <= 2'd0;
            pkt_b0          <= 8'd0;
            pkt_b1          <= 8'd0;
            pkt_timer       <= 24'd0;
            is_break        <= 1'b0;
            is_ext          <= 1'b0;
            confirm_held    <= 1'b0;
            quiz_held       <= 4'd0;
            help_held       <= 2'd0;
            quiet_cnt       <= 22'd0;
            mouse_x         <= 10'd320;
            mouse_y         <= 10'd240;
            btn_left        <= 1'b0;
            btn_right       <= 1'b0;
            left_press      <= 1'b0;
            left_release    <= 1'b0;
            right_press     <= 1'b0;
            kbd_up          <= 1'b0;
            kbd_down        <= 1'b0;
            kbd_left        <= 1'b0;
            kbd_right       <= 1'b0;
            kbd_confirm     <= 1'b0;
            kbd_slot_set    <= 1'b0;
            kbd_slot_val    <= 2'd0;
            kbd_cycle_slot  <= 1'b0;
            kbd_quiz_toggle <= 4'd0;
            kbd_shuffle     <= 1'b0;
            kbd_hammer      <= 1'b0;
        end else begin
            tx_req          <= 1'b0;
            if (rx_valid) begin
                dbg_last_rx <= rx_byte;
                dbg_rx_cnt  <= dbg_rx_cnt + 4'd1;
            end
            left_press      <= 1'b0;
            left_release    <= 1'b0;
            right_press     <= 1'b0;
            kbd_up          <= 1'b0;
            kbd_down        <= 1'b0;
            kbd_left        <= 1'b0;
            kbd_right       <= 1'b0;
            kbd_confirm     <= 1'b0;
            kbd_slot_set    <= 1'b0;
            kbd_cycle_slot  <= 1'b0;
            kbd_quiz_toggle <= 4'd0;
            kbd_shuffle     <= 1'b0;
            kbd_hammer      <= 1'b0;

            case (mgr_st)
                M_LISTEN: begin
                    if (rx_valid) begin
                        if (rx_byte == 8'hAA) begin
                            // Device just powered/plugged and sent BAT -> wait for 0x00 ID
                            mgr_timer <= ID_WAIT[25:0];
                            mgr_st    <= M_WAIT_BAT_ID;
                        end else if (rx_byte == 8'hF0 || rx_byte == 8'hE0) begin
                            // Definitely a keyboard key sequence already streaming
                            dev_mode <= DEV_KBD;
                            is_break <= (rx_byte == 8'hF0);
                            is_ext   <= (rx_byte == 8'hE0);
                            mgr_st   <= M_ACTIVE;
                        end else if (rx_byte != 8'hFA && rx_byte != 8'h00) begin
                            // Active device byte arrived before init -> monitor in M_ACTIVE
                            if (rx_byte[3] == 1'b1) begin
                                pkt_b0    <= rx_byte;
                                pkt_idx   <= 2'd1;
                                pkt_timer <= BIT_TIMEOUT[23:0];
                                mgr_st    <= M_ACTIVE;
                            end
                        end
                    end else if (mgr_timer == 26'd0) begin
                        if (skip_ff_next) begin
                            skip_ff_next <= 1'b0;
                            mgr_st       <= M_SEND_F2;
                        end else begin
                            mgr_st <= M_SEND_FF;
                        end
                    end else begin
                        mgr_timer <= mgr_timer - 26'd1;
                    end
                end

                M_SEND_FF: begin
                    if (ll_st == L_IDLE) begin
                        tx_cmd    <= 8'hFF; // Reset
                        tx_req    <= 1'b1;
                        mgr_timer <= CMD_TIMEOUT[25:0];
                        mgr_st    <= M_WAIT_FF_ACK;
                    end else if (mgr_timer == 26'd0) begin
                        mgr_timer <= RETRY_CYCLES[25:0];
                        mgr_st    <= M_LISTEN;
                    end else begin
                        mgr_timer <= mgr_timer - 26'd1;
                    end
                end

                M_WAIT_FF_ACK: begin
                    if (tx_done && !tx_ok) begin
                        // No device pulled ACK on 0xFF -> try direct 0xF2/0xF4 next cycle
                        skip_ff_next <= 1'b1;
                        mgr_timer    <= RETRY_CYCLES[25:0];
                        mgr_st       <= M_LISTEN;
                    end else if (rx_valid) begin
                        if (rx_byte == 8'hFA) begin
                            mgr_timer <= BAT_TIMEOUT[25:0];
                            mgr_st    <= M_WAIT_BAT;
                        end else if (rx_byte == 8'hAA) begin
                            mgr_timer <= ID_WAIT[25:0];
                            mgr_st    <= M_WAIT_BAT_ID;
                        end else begin
                            skip_ff_next <= 1'b1;
                            mgr_st       <= M_SEND_F2;
                        end
                    end else if (tx_done && tx_ok) begin
                        mgr_timer <= CMD_TIMEOUT[25:0];
                    end else if (ll_st == L_IDLE || ll_st == L_RX_BITS) begin
                        if (mgr_timer == 26'd0) begin
                            skip_ff_next <= 1'b1;
                            mgr_st       <= M_SEND_F2;
                        end else begin
                            mgr_timer <= mgr_timer - 26'd1;
                        end
                    end
                end

                M_WAIT_BAT: begin
                    if (rx_valid) begin
                        if (rx_byte == 8'hAA) begin
                            mgr_timer <= ID_WAIT[25:0];
                            mgr_st    <= M_WAIT_BAT_ID;
                        end else begin
                            mgr_st <= M_SEND_F2;
                        end
                    end else if (tx_done && tx_ok) begin
                        mgr_timer <= BAT_TIMEOUT[25:0];
                    end else if (ll_st == L_IDLE || ll_st == L_RX_BITS) begin
                        if (mgr_timer == 26'd0) begin
                            skip_ff_next <= 1'b1;
                            mgr_st       <= M_SEND_F2;
                        end else begin
                            mgr_timer <= mgr_timer - 26'd1;
                        end
                    end
                end

                M_WAIT_BAT_ID: begin
                    if (rx_valid && (rx_byte == 8'h00 || rx_byte == 8'h03 || rx_byte == 8'h04)) begin
                        dev_mode <= DEV_MOUSE;
                        mgr_st   <= M_SEND_F4;
                    end else if (rx_valid || mgr_timer == 26'd0) begin
                        mgr_st   <= M_SEND_F2;
                    end else begin
                        mgr_timer <= mgr_timer - 26'd1;
                    end
                end

                M_SEND_F2: begin
                    if (ll_st == L_IDLE) begin
                        tx_cmd    <= 8'hF2; // Read Device ID
                        tx_req    <= 1'b1;
                        mgr_timer <= CMD_TIMEOUT[25:0];
                        mgr_st    <= M_WAIT_F2_ACK;
                    end else if (mgr_timer == 26'd0) begin
                        mgr_st <= M_SEND_F4;
                    end else begin
                        mgr_timer <= mgr_timer - 26'd1;
                    end
                end

                M_WAIT_F2_ACK: begin
                    if (tx_done && !tx_ok) begin
                        mgr_st <= M_SEND_F4;
                    end else if (rx_valid) begin
                        if (rx_byte == 8'hFA) begin
                            mgr_timer <= ID_WAIT[25:0];
                            mgr_st    <= M_WAIT_F2_ID0;
                        end else if (rx_byte == 8'hAA) begin
                            mgr_timer <= ID_WAIT[25:0];
                            mgr_st    <= M_WAIT_BAT_ID;
                        end else begin
                            mgr_st <= M_SEND_F4;
                        end
                    end else if (tx_done && tx_ok) begin
                        mgr_timer <= CMD_TIMEOUT[25:0];
                    end else if (ll_st == L_IDLE || ll_st == L_RX_BITS) begin
                        if (mgr_timer == 26'd0) mgr_st <= M_SEND_F4;
                        else mgr_timer <= mgr_timer - 26'd1;
                    end
                end

                M_WAIT_F2_ID0: begin
                    if (rx_valid) begin
                        if (rx_byte == 8'h00 || rx_byte == 8'h03 || rx_byte == 8'h04) begin
                            dev_mode <= DEV_MOUSE;
                            mgr_st   <= M_SEND_F4;
                        end else if (rx_byte == 8'hAB) begin
                            dev_mode  <= DEV_KBD;
                            mgr_timer <= ID_WAIT[25:0];
                            mgr_st    <= M_WAIT_F2_ID1;
                        end else begin
                            mgr_st <= M_SEND_F4;
                        end
                    end else if (mgr_timer == 26'd0) begin
                        // Never assume Keyboard on timeout; enable streaming and detect from real bytes!
                        mgr_st <= M_SEND_F4;
                    end else begin
                        mgr_timer <= mgr_timer - 26'd1;
                    end
                end

                M_WAIT_F2_ID1: begin
                    if (rx_valid || mgr_timer == 26'd0) begin
                        mgr_st <= M_SEND_F4;
                    end else begin
                        mgr_timer <= mgr_timer - 26'd1;
                    end
                end

                M_SEND_F4: begin
                    if (ll_st == L_IDLE) begin
                        tx_cmd    <= 8'hF4; // Enable Data Reporting (Mouse) / Enable Scanning (Keyboard)
                        tx_req    <= 1'b1;
                        mgr_timer <= CMD_TIMEOUT[25:0];
                        mgr_st    <= M_WAIT_F4_ACK;
                    end
                end

                M_WAIT_F4_ACK: begin
                    if (tx_done && !tx_ok) begin
                        if (dev_mode == DEV_NONE) begin
                            mgr_timer <= RETRY_CYCLES[25:0];
                            mgr_st    <= M_LISTEN;
                        end else begin
                            mgr_st    <= M_ACTIVE;
                            mgr_timer <= RETRY_CYCLES[25:0];
                        end
                    end else if (rx_valid && rx_byte == 8'hFA) begin
                        pkt_idx   <= 2'd0;
                        is_break  <= 1'b0;
                        is_ext    <= 1'b0;
                        mgr_timer <= RETRY_CYCLES[25:0];
                        mgr_st    <= M_ACTIVE;
                    end else if (tx_done && tx_ok) begin
                        mgr_timer <= CMD_TIMEOUT[25:0];
                    end else if (ll_st == L_IDLE || ll_st == L_RX_BITS) begin
                        if (mgr_timer == 26'd0) begin
                            pkt_idx   <= 2'd0;
                            mgr_timer <= RETRY_CYCLES[25:0];
                            mgr_st    <= M_ACTIVE;
                        end else begin
                            mgr_timer <= mgr_timer - 26'd1;
                        end
                    end
                end

                M_ACTIVE: begin
                    if (pkt_idx != 2'd0) begin
                        if (pkt_timer == 24'd0) pkt_idx <= 2'd0;
                        else pkt_timer <= pkt_timer - 24'd1;
                    end
                    if (rx_valid) quiet_cnt <= 22'd0;
                    else if (!(&quiet_cnt)) quiet_cnt <= quiet_cnt + 22'd1;

                    // If no device confirmed yet, periodically re-probe only after quiet idle
                    if (dev_mode == DEV_NONE) begin
                        if (rx_valid || ll_st != L_IDLE || pkt_idx != 2'd0) begin
                            mgr_timer <= RETRY_CYCLES[25:0];
                        end else if (mgr_timer == 26'd0) begin
                            if (skip_ff_next) begin
                                skip_ff_next <= 1'b0;
                                mgr_st       <= M_SEND_F2;
                            end else begin
                                mgr_st <= M_SEND_FF;
                            end
                        end else begin
                            mgr_timer <= mgr_timer - 26'd1;
                        end
                    end

                    if (rx_valid) begin
                        // Handle device hot-plug BAT signal (0xAA) after quiet gap or when non-mouse
                        if ((pkt_idx == 2'd0 && !is_break && !is_ext) && rx_byte == 8'hAA &&
                            (dev_mode != DEV_MOUSE || quiet_cnt >= 22'd2500000)) begin
                            dev_mode  <= DEV_NONE;
                            btn_left  <= 1'b0;
                            btn_right <= 1'b0;
                            mgr_timer <= ID_WAIT[25:0];
                            mgr_st    <= M_WAIT_BAT_ID;
                        end else if (dev_mode == DEV_MOUSE || (dev_mode == DEV_NONE && (pkt_idx != 2'd0 || rx_byte[3] == 1'b1) &&
                                     rx_byte != 8'hF0 && rx_byte != 8'hE0 && rx_byte != 8'hFA && rx_byte != 8'hFE)) begin
                            // 3-byte PS/2 Mouse Stream Packet (also passive auto-promotes DEV_NONE -> DEV_MOUSE on 3rd byte!)
                            pkt_timer <= BIT_TIMEOUT[23:0];
                            case (pkt_idx)
                                2'd0: begin
                                    if (rx_byte[3] == 1'b1) begin
                                        pkt_b0  <= rx_byte;
                                        pkt_idx <= 2'd1;
                                    end
                                end
                                2'd1: begin
                                    pkt_b1  <= rx_byte;
                                    pkt_idx <= 2'd2;
                                end
                                2'd2: begin
                                    pkt_idx <= 2'd0;
                                    if (dev_mode == DEV_NONE) dev_mode <= DEV_MOUSE;
                                    if (!pkt_b0[6]) begin
                                        if (next_x < 11'sd0)        mouse_x <= 10'd0;
                                        else if (next_x > 11'sd639) mouse_x <= 10'd639;
                                        else                        mouse_x <= next_x[9:0];
                                    end
                                    if (!pkt_b0[7]) begin
                                        if (next_y < 11'sd0)        mouse_y <= 10'd0;
                                        else if (next_y > 11'sd479) mouse_y <= 10'd479;
                                        else                        mouse_y <= next_y[9:0];
                                    end
                                    btn_left     <= pkt_b0[0];
                                    btn_right    <= pkt_b0[1];
                                    left_press   <= !btn_left && pkt_b0[0];
                                    left_release <= btn_left && !pkt_b0[0];
                                    right_press  <= !btn_right && pkt_b0[1];
                                end
                                default: pkt_idx <= 2'd0;
                            endcase
                        end else begin
                            // Keyboard Scan Code Set 2 (promotes DEV_NONE -> DEV_KBD on F0/E0 or non-sync key byte)
                            if (rx_byte == 8'hF0) begin
                                is_break <= 1'b1;
                                dev_mode <= DEV_KBD;
                                pkt_idx  <= 2'd0;
                            end else if (rx_byte == 8'hE0) begin
                                is_ext   <= 1'b1;
                                dev_mode <= DEV_KBD;
                                pkt_idx  <= 2'd0;
                            end else if (dev_mode == DEV_NONE) begin
                                // Ignore stray ACK/Resend/00 while awaiting real keyboard break/ext
                                if (rx_byte != 8'h00 && rx_byte != 8'hFA && rx_byte != 8'hFE) begin
                                    dev_mode <= DEV_KBD;
                                    pkt_idx  <= 2'd0;
                                end
                            end else begin
                                // Decode confirmed DEV_KBD make/break
                                is_break <= 1'b0;
                                is_ext   <= 1'b0;
                                if (is_break) begin
                                    if (rx_byte == 8'h29 || rx_byte == 8'h5A) confirm_held <= 1'b0;
                                    if (rx_byte == 8'h1A) quiz_held[3] <= 1'b0;
                                    if (rx_byte == 8'h22) quiz_held[2] <= 1'b0;
                                    if (rx_byte == 8'h21) quiz_held[1] <= 1'b0;
                                    if (rx_byte == 8'h2A) quiz_held[0] <= 1'b0;
                                    if (rx_byte == 8'h2D) help_held[0] <= 1'b0;
                                    if (rx_byte == 8'h33) help_held[1] <= 1'b0;
                                end else begin
                                    if (is_ext) begin
                                        case (rx_byte)
                                            8'h75: kbd_up    <= 1'b1; // Up Arrow
                                            8'h72: kbd_down  <= 1'b1; // Down Arrow
                                            8'h6B: kbd_left  <= 1'b1; // Left Arrow
                                            8'h74: kbd_right <= 1'b1; // Right Arrow
                                            8'h5A: if (!confirm_held) begin kbd_confirm <= 1'b1; confirm_held <= 1'b1; end // KP Enter
                                        endcase
                                    end else begin
                                        case (rx_byte)
                                            8'h1D: kbd_up    <= 1'b1; // W
                                            8'h1B: kbd_down  <= 1'b1; // S
                                            8'h1C: kbd_left  <= 1'b1; // A
                                            8'h23: kbd_right <= 1'b1; // D
                                            8'h29, 8'h5A: if (!confirm_held) begin kbd_confirm <= 1'b1; confirm_held <= 1'b1; end // Space / Enter
                                            8'h16: begin kbd_slot_set <= 1'b1; kbd_slot_val <= 2'd0; end // '1'
                                            8'h1E: begin kbd_slot_set <= 1'b1; kbd_slot_val <= 2'd1; end // '2'
                                            8'h26: begin kbd_slot_set <= 1'b1; kbd_slot_val <= 2'd2; end // '3'
                                            8'h15, 8'h24, 8'h0D: kbd_cycle_slot <= 1'b1; // Q / E / Tab
                                            8'h2D: if (!help_held[0]) begin kbd_shuffle <= 1'b1; help_held[0] <= 1'b1; end // R -> SHUFFLE
                                            8'h33: if (!help_held[1]) begin kbd_hammer  <= 1'b1; help_held[1] <= 1'b1; end // H -> HAMMER
                                            8'h1A: if (!quiz_held[3]) begin kbd_quiz_toggle[3] <= 1'b1; quiz_held[3] <= 1'b1; end // Z -> SW3
                                            8'h22: if (!quiz_held[2]) begin kbd_quiz_toggle[2] <= 1'b1; quiz_held[2] <= 1'b1; end // X -> SW2
                                            8'h21: if (!quiz_held[1]) begin kbd_quiz_toggle[1] <= 1'b1; quiz_held[1] <= 1'b1; end // C -> SW1
                                            8'h2A: if (!quiz_held[0]) begin kbd_quiz_toggle[0] <= 1'b1; quiz_held[0] <= 1'b1; end // V -> SW0
                                        endcase
                                    end
                                end
                            end
                        end
                    end
                end

                default: mgr_st <= M_LISTEN;
            endcase
        end
    end
endmodule
