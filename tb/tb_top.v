module tb_top;
    reg CLK100MHZ = 0;
    reg CPU_RESETN = 1;
    reg BTNU = 0, BTND = 0, BTNL = 0, BTNR = 0, BTNC = 0;
    reg [15:0] SW = 16'd0;
    tri1 PS2_CLK, PS2_DATA;
    wire [3:0] VGA_R, VGA_G, VGA_B;
    wire VGA_HS, VGA_VS;
    wire [7:0] AN;
    wire CA, CB, CC, CD, CE, CF, CG, DP;
    wire [15:0] LED;
    wire LED16_R, LED16_G, LED16_B, AUD_PWM, AUD_SD;
    integer i, guard;
    reg saw_hs_low;
    reg fail = 0;

    top dut (
        .CLK100MHZ(CLK100MHZ), .CPU_RESETN(CPU_RESETN),
        .BTNU(BTNU), .BTND(BTND), .BTNL(BTNL), .BTNR(BTNR), .BTNC(BTNC), .SW(SW),
        .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .AN(AN), .CA(CA), .CB(CB), .CC(CC), .CD(CD), .CE(CE), .CF(CF), .CG(CG), .DP(DP),
        .LED(LED), .LED16_R(LED16_R), .LED16_G(LED16_G), .LED16_B(LED16_B),
        .AUD_PWM(AUD_PWM), .AUD_SD(AUD_SD)
    );
    defparam dut.u_in.DEBOUNCE_CYCLES = 4;
    defparam dut.u_tick.TICK_CYCLES = 10;
    defparam dut.u_seg.DIV = 8;
    defparam dut.u_gc.CLEAR_FX_CYCLES = 32;
    defparam dut.u_gc.CUTSCENE_CYCLES = 32;
    defparam dut.u_gc.AUTO_CYCLES = 64;

    // Info cards (state 19) wait for BTNC: the testbench dismisses them right away
    always @(posedge CLK100MHZ) begin
        if (dut.u_gc.state == 5'd19) force dut.u_gc.pulse_c = 1'b1;
        else release dut.u_gc.pulse_c;
    end

    always #5 CLK100MHZ = ~CLK100MHZ;
    initial begin
        SW = 16'd0; BTNU = 0; saw_hs_low = 0;
        SW[12] = 1'b1; // Grade B (3'd3, score 750)
        repeat (6) @(posedge CLK100MHZ);
        CPU_RESETN = 1'b0;
        repeat (16) @(posedge CLK100MHZ);
        CPU_RESETN = 1'b1;
        repeat (20) @(posedge CLK100MHZ);
        if (dut.u_gc.state !== 5'd13) fail = 1;

        BTNC = 1'b1;
        for (i = 0; i < 400; i = i + 1) @(posedge CLK100MHZ);
        BTNC = 1'b0;
        guard = 0;
        while (dut.u_gc.state !== 5'd1 && guard < 400) begin
            @(posedge CLK100MHZ); guard = guard + 1;
        end
        if (dut.u_gc.state !== 5'd1 || LED[4:0] !== 5'h0f || dut.score !== 14'd750) fail = 1;

        // Flip SW[15] UP mid-game: must NOT reset to S_START, must jump to Grade F (score 0)!
        SW[15] = 1'b1;
        repeat (60) @(posedge CLK100MHZ);
        if (dut.u_gc.state == 5'd13 || dut.grade !== 3'd0 || dut.score !== 14'd0) fail = 1;
        // Flip SW[11] UP mid-game -> Grade A (score 1200)
        SW[11] = 1'b1;
        repeat (60) @(posedge CLK100MHZ);
        if (dut.grade !== 3'd4 || dut.score !== 14'd1200) fail = 1;
        // Flip SW[13] UP mid-game -> Grade C (score 400)
        SW[13] = 1'b1;
        repeat (60) @(posedge CLK100MHZ);
        if (dut.grade !== 3'd2 || dut.score !== 14'd400) fail = 1;

        // Jump back to Grade B for LED check
        SW = 16'd0;
        repeat (10) @(posedge CLK100MHZ);
        SW[12] = 1'b1;
        repeat (60) @(posedge CLK100MHZ);

        SW[3:0] = 4'h5;
        BTNU = 1'b1;
        for (i = 0; i < 200; i = i + 1) @(posedge CLK100MHZ);
        if (LED[8] !== 1'b1) fail = 1; // live button indicator
        BTNU = 1'b0;
        for (i = 0; i < 3300; i = i + 1) begin
            @(posedge CLK100MHZ);
            if (VGA_HS == 1'b0) saw_hs_low = 1'b1;
        end
        if (LED[4:0] !== 5'h0f || !saw_hs_low || fail)
            $display("FAIL top: grade_led=%b hs=%b fail=%b state=%0d score=%0d", LED[4:0], saw_hs_low, fail, dut.u_gc.state, dut.score);
        else begin
            CPU_RESETN = 1'b0;
            repeat (16) @(posedge CLK100MHZ);
            CPU_RESETN = 1'b1;
            repeat (20) @(posedge CLK100MHZ);
            if (dut.u_gc.state !== 5'd13 || LED[4:0] !== 5'h0f)
                $display("FAIL top: cpu_resetn state=%d led=%b", dut.u_gc.state, LED[4:0]);
            else
                $display("PASS top");
        end
        $finish;
    end
endmodule
