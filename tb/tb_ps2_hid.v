module tb_ps2_hid;
    reg clk = 0;
    reg rst_n = 0;
    tri1 ps2_clk;
    tri1 ps2_data;
    reg dev_clk_low = 0;
    reg dev_data_low = 0;

    assign ps2_clk  = dev_clk_low  ? 1'b0 : 1'bz;
    assign ps2_data = dev_data_low ? 1'b0 : 1'bz;

    wire [1:0] dev_mode;
    wire mouse_active, kbd_active, rx_activity;
    wire [3:0] dbg_mgr_st, dbg_rx_cnt;
    wire [7:0] dbg_last_rx;
    wire [1:0] dbg_lines;
    wire [9:0] mouse_x, mouse_y;
    wire btn_left, btn_right, left_press, left_release, right_press;
    wire kbd_up, kbd_down, kbd_left, kbd_right, kbd_confirm;
    wire kbd_slot_set, kbd_cycle_slot;
    wire [1:0] kbd_slot_val;
    wire [3:0] kbd_quiz_toggle;
    wire kbd_shuffle, kbd_hammer;
    integer n_shuf = 0, n_ham = 0;

    ps2_hid #(
        .LISTEN_CYCLES(40),
        .INHIBIT_CYCLES(30),
        .RTS_CYCLES(15),
        .REL_SETTLE(4),
        .CMD_TIMEOUT(4000),
        .ID_WAIT(700),
        .BAT_TIMEOUT(1500),
        .BIT_TIMEOUT(800),
        .RETRY_CYCLES(600)
    ) dut (
        .clk(clk), .rst_n(rst_n),
        .ps2_clk(ps2_clk), .ps2_data(ps2_data),
        .dev_mode(dev_mode), .mouse_active(mouse_active), .kbd_active(kbd_active),
        .rx_activity(rx_activity),
        .dbg_mgr_st(dbg_mgr_st), .dbg_last_rx(dbg_last_rx),
        .dbg_rx_cnt(dbg_rx_cnt), .dbg_lines(dbg_lines),
        .mouse_x(mouse_x), .mouse_y(mouse_y),
        .btn_left(btn_left), .btn_right(btn_right),
        .left_press(left_press), .left_release(left_release), .right_press(right_press),
        .kbd_up(kbd_up), .kbd_down(kbd_down), .kbd_left(kbd_left), .kbd_right(kbd_right),
        .kbd_confirm(kbd_confirm), .kbd_slot_set(kbd_slot_set), .kbd_slot_val(kbd_slot_val),
        .kbd_cycle_slot(kbd_cycle_slot), .kbd_quiz_toggle(kbd_quiz_toggle),
        .kbd_shuffle(kbd_shuffle), .kbd_hammer(kbd_hammer)
    );

    always #20 clk = ~clk; // 25 MHz

    reg fail = 0;
    reg [8:0] captured_tx = 9'd0;
    reg seen_lp, seen_lr, seen_rp;
    reg seen_u, seen_d, seen_l, seen_r, seen_conf, seen_slot, seen_cyc;
    reg [1:0] last_slot;
    reg [3:0] seen_quiz;

    always @(posedge clk) begin
        if (left_press)     seen_lp <= 1'b1;
        if (left_release)   seen_lr <= 1'b1;
        if (right_press)    seen_rp <= 1'b1;
        if (kbd_up)         seen_u <= 1'b1;
        if (kbd_down)       seen_d <= 1'b1;
        if (kbd_left)       seen_l <= 1'b1;
        if (kbd_right)      seen_r <= 1'b1;
        if (kbd_confirm)    seen_conf <= 1'b1;
        if (kbd_slot_set) begin seen_slot <= 1'b1; last_slot <= kbd_slot_val; end
        if (kbd_cycle_slot) seen_cyc <= 1'b1;
        seen_quiz <= seen_quiz | kbd_quiz_toggle;
        if (kbd_shuffle) n_shuf = n_shuf + 1;
        if (kbd_hammer)  n_ham  = n_ham + 1;
    end

    task recv_host_cmd;
        output [7:0] byte_out;
        output       par_out;
        integer i;
        begin
            wait (ps2_clk === 1'b0);
            wait (ps2_clk === 1'b1 && ps2_data === 1'b0);
            repeat (14) @(posedge clk);
            for (i = 0; i < 9; i = i + 1) begin
                dev_clk_low = 1; repeat (16) @(posedge clk);
                dev_clk_low = 0; repeat (16) @(posedge clk);
                captured_tx[i] = ps2_data;
            end
            // 10th clock: stop bit
            dev_clk_low = 1; repeat (16) @(posedge clk);
            dev_clk_low = 0; repeat (16) @(posedge clk);
            // 11th clock: device pulls DATA low for ACK
            dev_data_low = 1; repeat (6) @(posedge clk);
            dev_clk_low = 1; repeat (16) @(posedge clk);
            dev_clk_low = 0; dev_data_low = 0;
            repeat (20) @(posedge clk);
            byte_out = captured_tx[7:0];
            par_out  = captured_tx[8];
        end
    endtask

    task dev_send_byte;
        input [7:0] data;
        reg parity;
        integer i;
        begin
            parity = ~(^data);
            dev_data_low = 1; repeat (10) @(posedge clk);
            dev_clk_low = 1;  repeat (16) @(posedge clk);
            dev_clk_low = 0;  repeat (16) @(posedge clk);
            for (i = 0; i < 8; i = i + 1) begin
                dev_data_low = ~data[i]; repeat (4) @(posedge clk);
                dev_clk_low = 1; repeat (16) @(posedge clk);
                dev_clk_low = 0; repeat (16) @(posedge clk);
            end
            dev_data_low = ~parity; repeat (4) @(posedge clk);
            dev_clk_low = 1; repeat (16) @(posedge clk);
            dev_clk_low = 0; repeat (16) @(posedge clk);
            dev_data_low = 0; repeat (4) @(posedge clk);
            dev_clk_low = 1; repeat (16) @(posedge clk);
            dev_clk_low = 0; repeat (16) @(posedge clk);
        end
    endtask

    task send_mouse_pkt;
        input [7:0] b0, b1, b2;
        begin
            dev_send_byte(b0);
            dev_send_byte(b1);
            dev_send_byte(b2);
            repeat (8) @(posedge clk);
        end
    endtask

    reg [7:0] cmd;
    reg       par;

    initial begin
        // ---- TEST 1: USB Boot Mouse Init (0xFF -> FA/AA/00 -> 0xF4 -> FA) + Drag ----
        rst_n = 0; repeat (5) @(negedge clk); rst_n = 1;

        recv_host_cmd(cmd, par);
        if (cmd !== 8'hFF || par !== 1'b1) begin $display("FAIL ps2_hid: exp FF got %h", cmd); fail = 1; end
        dev_send_byte(8'hFA);
        dev_send_byte(8'hAA);
        dev_send_byte(8'h00);

        recv_host_cmd(cmd, par);
        if (cmd !== 8'hF4 || par !== 1'b0) begin $display("FAIL ps2_hid: exp F4 got %h", cmd); fail = 1; end
        dev_send_byte(8'hFA);
        repeat (10) @(posedge clk);
        if (!mouse_active || dev_mode !== 2'd1) begin $display("FAIL ps2_hid: mouse not active"); fail = 1; end

        seen_lp = 0; seen_lr = 0; seen_rp = 0;
        send_mouse_pkt(8'b0000_1001, 8'd20, 8'd10); // x=340, y=230, left press
        if (mouse_x !== 10'd340 || mouse_y !== 10'd230 || !btn_left || !seen_lp) fail = 1;

        send_mouse_pkt(8'b0010_1000, 8'd50, 8'hEC); // x=390, y=250, left release
        if (mouse_x !== 10'd390 || mouse_y !== 10'd250 || btn_left || !seen_lr) fail = 1;

        send_mouse_pkt(8'b0001_1010, 8'h00, 8'hFF); // clamp y=0, right press
        if (mouse_x !== 10'd134 || mouse_y !== 10'd0 || !btn_right || !seen_rp) fail = 1;

        // ---- TEST 2: Reset & USB Keyboard Init (0xFF -> FA/AA -> 0xF2 -> FA/AB/83 -> 0xF4 -> FA) ----
        rst_n = 0; repeat (5) @(negedge clk); rst_n = 1;
        seen_u = 0; seen_d = 0; seen_l = 0; seen_r = 0; seen_conf = 0;
        seen_slot = 0; seen_cyc = 0; seen_quiz = 4'd0;

        recv_host_cmd(cmd, par);
        if (cmd !== 8'hFF) fail = 1;
        dev_send_byte(8'hFA);
        dev_send_byte(8'hAA);

        recv_host_cmd(cmd, par);
        if (cmd !== 8'hF2) begin $display("FAIL ps2_hid: exp F2 got %h", cmd); fail = 1; end
        dev_send_byte(8'hFA);
        dev_send_byte(8'hAB);
        dev_send_byte(8'h83);

        recv_host_cmd(cmd, par);
        if (cmd !== 8'hF4) fail = 1;
        dev_send_byte(8'hFA);
        repeat (10) @(posedge clk);
        if (!kbd_active || dev_mode !== 2'd2) begin $display("FAIL ps2_hid: kbd not active"); fail = 1; end

        // Extended Arrow Up/Down/Left/Right + Space (with break) + '2' + Tab + 'Z'
        dev_send_byte(8'hE0); dev_send_byte(8'h75); // Up
        dev_send_byte(8'hE0); dev_send_byte(8'h72); // Down
        dev_send_byte(8'hE0); dev_send_byte(8'h6B); // Left
        dev_send_byte(8'hE0); dev_send_byte(8'h74); // Right
        dev_send_byte(8'h29); // Space press
        dev_send_byte(8'hF0); dev_send_byte(8'h29); // Space release
        dev_send_byte(8'h1E); // '2' -> slot 1
        dev_send_byte(8'h0D); // Tab -> cycle slot
        dev_send_byte(8'h1A); // Z -> quiz bit 3
        // R held (typematic repeat counts once), released, pressed again; H once
        dev_send_byte(8'h2D); dev_send_byte(8'h2D);
        dev_send_byte(8'hF0); dev_send_byte(8'h2D);
        dev_send_byte(8'h2D); dev_send_byte(8'hF0); dev_send_byte(8'h2D);
        dev_send_byte(8'h33); dev_send_byte(8'hF0); dev_send_byte(8'h33);
        repeat (10) @(posedge clk);
        if (n_shuf != 2 || n_ham != 1) begin
            $display("FAIL ps2_hid: helper keys shuffle=%0d (exp 2) hammer=%0d (exp 1)", n_shuf, n_ham);
            fail = 1;
        end
        if (!seen_u || !seen_d || !seen_l || !seen_r || !seen_conf || !seen_slot || last_slot !== 2'd1 || !seen_cyc || seen_quiz !== 4'b1000) begin
            $display("FAIL ps2_hid: kbd flags u=%b d=%b l=%b r=%b c=%b sl=%b/%0d cyc=%b q=%b",
                     seen_u, seen_d, seen_l, seen_r, seen_conf, seen_slot, last_slot, seen_cyc, seen_quiz);
            fail = 1;
        end

        // ---- TEST 3: Hot-plug Mouse (0xAA + 0x00 while active) -> re-enables 0xF4 ----
        dev_send_byte(8'hAA);
        dev_send_byte(8'h00);
        recv_host_cmd(cmd, par);
        if (cmd !== 8'hF4) begin $display("FAIL ps2_hid: hotplug exp F4 got %h", cmd); fail = 1; end
        dev_send_byte(8'hFA);
        repeat (10) @(posedge clk);
        if (!mouse_active || dev_mode !== 2'd1) fail = 1;

        // ---- TEST 4: Picky Mouse Recovery (0xFF gets FA only -> no BAT -> F2 no ID -> MUST NOT falsely lock KEYBD; 1st packet promotes & moves!) ----
        rst_n = 0; repeat (5) @(negedge clk); rst_n = 1;
        recv_host_cmd(cmd, par);
        if (cmd !== 8'hFF) fail = 1;
        dev_send_byte(8'hFA); // ACK only, no AA BAT!
        recv_host_cmd(cmd, par);
        if (cmd !== 8'hF2) begin $display("FAIL ps2_hid: fallback exp F2 got %h", cmd); fail = 1; end
        dev_send_byte(8'hFA); // ACK only, no ID bytes!
        recv_host_cmd(cmd, par);
        if (cmd !== 8'hF4) begin $display("FAIL ps2_hid: fallback exp F4 got %h", cmd); fail = 1; end
        dev_send_byte(8'hFA);
        repeat (10) @(posedge clk);
        if (kbd_active) begin $display("FAIL ps2_hid: wrongly guessed KEYBD on timeout!"); fail = 1; end
        // Send first real mouse packet cleanly; must BOTH promote DEV_MOUSE & apply (+15, +5) movement!
        send_mouse_pkt(8'b0000_1001, 8'd15, 8'd5);
        if (!mouse_active || mouse_x !== 10'd335 || mouse_y !== 10'd235 || !btn_left) begin
            $display("FAIL ps2_hid: passive promote m=%b x=%0d y=%0d bl=%b", mouse_active, mouse_x, mouse_y, btn_left);
            fail = 1;
        end

        if (!fail) $display("PASS ps2_hid");
        $finish;
    end
endmodule
