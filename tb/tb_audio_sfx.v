module tb_audio_sfx;
    reg clk = 0, rst_n = 0, mute = 0;
    reg sfx_move = 0, sfx_place = 0, sfx_clear = 0, sfx_defuse = 0, sfx_explode = 0;
    reg sfx_quiz_ok = 0, sfx_quiz_bad = 0, sfx_promote = 0, sfx_win = 0, sfx_gameover = 0, sfx_bell = 0;
    wire aud_pwm, aud_sd;
    integer hi_cnt = 0, lo_cnt = 0, i;
    reg fail = 0;

    audio_sfx dut(
        .clk(clk), .rst_n(rst_n), .mute(mute),
        .sfx_move(sfx_move), .sfx_place(sfx_place), .sfx_clear(sfx_clear),
        .sfx_defuse(sfx_defuse), .sfx_explode(sfx_explode),
        .sfx_quiz_ok(sfx_quiz_ok), .sfx_quiz_bad(sfx_quiz_bad),
        .sfx_promote(sfx_promote), .sfx_win(sfx_win), .sfx_gameover(sfx_gameover),
        .sfx_bell(sfx_bell),
        .aud_pwm(aud_pwm), .aud_sd(aud_sd)
    );
    always #5 clk = ~clk;

    initial begin
        rst_n = 0; repeat (2) @(negedge clk); rst_n = 1; #1;
        if (!aud_sd) fail = 1;
        @(negedge clk); sfx_clear = 1; @(posedge clk); @(negedge clk); sfx_clear = 0;
        for (i = 0; i < 60000; i = i + 1) begin
            @(posedge clk);
            if (aud_pwm) hi_cnt = hi_cnt + 1;
            else         lo_cnt = lo_cnt + 1;
        end
        if (hi_cnt == 0 || lo_cnt == 0) fail = 1;
        // pencil scratch: noise must toggle the LFSR and stay active
        @(negedge clk); sfx_place = 1; @(posedge clk); @(negedge clk); sfx_place = 0;
        repeat (20000) @(posedge clk);
        if (dut.active_sfx !== 4'd2) fail = 1;
        if (dut.nz === 16'hACE1) fail = 1;
        // school chime: starts on the bell, a later promote does not cut it off
        @(negedge clk); sfx_bell = 1; @(posedge clk); @(negedge clk); sfx_bell = 0;
        repeat (100) @(posedge clk);
        @(negedge clk); sfx_promote = 1; @(posedge clk); @(negedge clk); sfx_promote = 0;
        repeat (100) @(posedge clk);
        if (dut.active_sfx !== 4'd11) fail = 1;
        if (dut.half_period !== 16'd18961) fail = 1;
        @(negedge clk); mute = 1; @(posedge clk); #1;
        if (aud_sd !== 1'b0) fail = 1;
        if (fail) $display("FAIL audio_sfx"); else $display("PASS audio_sfx");
        $finish;
    end
endmodule
