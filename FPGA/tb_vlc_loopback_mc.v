`timescale 1ns/1ps

module tb_vlc_loopback_mc;
    parameter N_FRAMES  = 200;
    parameter MC_RUNS   = 10;
    parameter FLIP_PPM  = 6;   // per 10000 sample clocks
    parameter BURST_PPM = 3;   // per 10000 sample clocks
    parameter BURST_LEN = 4;   // sample clocks
    localparam OVERSAMPLE = 8;

    reg clk_rx;
    reg clk_tx;
    reg [2:0] tx_div;
    reg rst_n;
    reg trigger;
    reg [7:0] sw_data;

    wire led_tx;
    wire tx_busy;
    wire tx_frame_start, tx_frame_done;
    wire [7:0] tx_seq_dbg, tx_payload_dbg;

    reg rx_in_async;
    reg [7:0] burst_left;
    integer rnd0, rnd1;
    integer seed0, seed1;
    integer sample_bits, sample_flip_bits;

    wire [7:0] led_out;
    wire crc_ok_dbg, frame_ok_dbg, frame_err_dbg;
    wire [7:0] rx_seq_dbg, rx_payload_dbg;
    wire preamble_hit_dbg, sfd_hit_dbg, sync_fail_dbg;
    wire rx_any_err_dbg;

    integer sent_frames, recv_ok_frames, recv_err_frames;
    integer payload_bit_err, matched_bits, total_payload_bits;
    integer pre_hit_cnt, sfd_hit_cnt, sync_fail_cnt;
    integer any_err_cnt;
    integer fsr_milli, cond_ber_ppm, eff_ber_ppm;
    integer i, trigger_gap, diff_bits;
    integer run_idx, run;
    integer sum_cond_ber_ppm, sum_eff_ber_ppm, sum_fsr_milli;

    reg [7:0] exp_payload [0:255];
    reg [255:0] got_seq;

    always #5 clk_rx = ~clk_rx; // 100MHz

    // tx clock divider: 12.5MHz
    always @(negedge clk_rx or negedge rst_n) begin
        if (!rst_n) begin
            tx_div <= 3'd0;
            clk_tx <= 1'b0;
        end else begin
            if (tx_div == 3'd3) begin
                tx_div <= 3'd0;
                clk_tx <= ~clk_tx;
            end else begin
                tx_div <= tx_div + 3'd1;
            end
        end
    end

    vlc_tx_top #(
        .CMD_W(8),
        .PREAMBLE16(16'hAAAA),
        .SFD8(8'hD2),
        .TYPE8(8'h01)
    ) u_tx (
        .clk(clk_tx),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .led_tx(led_tx),
        .tx_busy(tx_busy),
        .frame_start_dbg(tx_frame_start),
        .frame_done_dbg(tx_frame_done),
        .tx_seq_dbg(tx_seq_dbg),
        .tx_payload_dbg(tx_payload_dbg)
    );

    vlc_rx_top #(
        .PAYLOAD_W(8),
        .PREAMBLE16(16'hAAAA),
        .SFD8(8'hD2),
        .TYPE8(8'h01),
        .PRE_HD_THR(1),
        .SFD_HD_THR(0),
        .OVERSAMPLE(OVERSAMPLE),
        .FILTER_LEN(2),
        .BYPASS_FRONTEND(0)
    ) u_rx (
        .clk_sample(clk_rx),
        .rst_n(rst_n),
        .rx_in_async(rx_in_async),
        .led_out(led_out),
        .crc_ok_dbg(crc_ok_dbg),
        .frame_ok_dbg(frame_ok_dbg),
        .frame_err_dbg(frame_err_dbg),
        .rx_seq_dbg(rx_seq_dbg),
        .rx_payload_dbg(rx_payload_dbg),
        .preamble_hit_dbg(preamble_hit_dbg),
        .sfd_hit_dbg(sfd_hit_dbg),
        .sync_fail_dbg(sync_fail_dbg),
        .rx_any_err_dbg(rx_any_err_dbg)
    );

    function integer bit_diff8;
        input [7:0] a;
        input [7:0] b;
        integer k;
        begin
            bit_diff8 = 0;
            for (k = 0; k < 8; k = k + 1)
                if (a[k] ^ b[k]) bit_diff8 = bit_diff8 + 1;
        end
    endfunction

    // Sample-domain channel with random flips and bursts.
    always @(posedge clk_rx or negedge rst_n) begin
        if (!rst_n) begin
            rx_in_async <= 1'b0;
            burst_left <= 8'd0;
            sample_bits <= 0;
            sample_flip_bits <= 0;
            seed0 <= 32'h33335555 + run_idx * 32'h77;
            seed1 <= 32'hAAAA1111 + run_idx * 32'hBB;
        end else begin
            sample_bits <= sample_bits + 1;
            rx_in_async <= led_tx;
            if (burst_left != 0) begin
                rx_in_async <= ~led_tx;
                burst_left <= burst_left - 8'd1;
                sample_flip_bits <= sample_flip_bits + 1;
            end else begin
                rnd0 = ($random(seed0) & 32'h7fffffff) % 10000;
                rnd1 = ($random(seed1) & 32'h7fffffff) % 10000;
                if (rnd0 < BURST_PPM) begin
                    burst_left <= BURST_LEN - 1;
                    rx_in_async <= ~led_tx;
                    sample_flip_bits <= sample_flip_bits + 1;
                end else if (rnd1 < FLIP_PPM) begin
                    rx_in_async <= ~led_tx;
                    sample_flip_bits <= sample_flip_bits + 1;
                end
            end
        end
    end

    always @(posedge clk_tx or negedge rst_n) begin
        if (!rst_n) begin
            sent_frames <= 0;
            total_payload_bits <= 0;
            for (i = 0; i < 256; i = i + 1) exp_payload[i] <= 8'h00;
        end else if (tx_frame_start) begin
            sent_frames <= sent_frames + 1;
            exp_payload[tx_seq_dbg] <= tx_payload_dbg;
            total_payload_bits <= total_payload_bits + 8;
        end
    end

    always @(posedge clk_rx or negedge rst_n) begin
        if (!rst_n) begin
            recv_ok_frames <= 0;
            recv_err_frames <= 0;
            payload_bit_err <= 0;
            matched_bits <= 0;
            pre_hit_cnt <= 0;
            sfd_hit_cnt <= 0;
            sync_fail_cnt <= 0;
            any_err_cnt <= 0;
            got_seq <= 256'd0;
        end else begin
            if (preamble_hit_dbg) pre_hit_cnt <= pre_hit_cnt + 1;
            if (sfd_hit_dbg) sfd_hit_cnt <= sfd_hit_cnt + 1;
            if (sync_fail_dbg) sync_fail_cnt <= sync_fail_cnt + 1;
            if (rx_any_err_dbg) any_err_cnt <= any_err_cnt + 1;
            if (frame_err_dbg) recv_err_frames <= recv_err_frames + 1;
            if (frame_ok_dbg && !got_seq[rx_seq_dbg]) begin
                got_seq[rx_seq_dbg] <= 1'b1;
                recv_ok_frames <= recv_ok_frames + 1;
                diff_bits = bit_diff8(exp_payload[rx_seq_dbg], rx_payload_dbg);
                payload_bit_err <= payload_bit_err + diff_bits;
                matched_bits <= matched_bits + 8;
            end
        end
    end

    always @(posedge clk_tx or negedge rst_n) begin
        if (!rst_n) begin
            trigger <= 1'b0;
            sw_data <= 8'h10;
            trigger_gap <= 0;
        end else begin
            trigger <= 1'b0;
            if ((sent_frames < N_FRAMES) && !tx_busy) begin
                if (trigger_gap == 0) begin
                    trigger <= 1'b1;
                    sw_data <= sw_data + 8'h1D;
                    trigger_gap <= 5;
                end else begin
                    trigger_gap <= trigger_gap - 1;
                end
            end
        end
    end

    initial begin
        $dumpfile("fpga_loopback_mc.vcd");
        $dumpvars(0, tb_vlc_loopback_mc);

        clk_rx = 1'b0;
        clk_tx = 1'b0;
        tx_div = 3'd0;
        rst_n = 1'b0;
        trigger = 1'b0;
        sw_data = 8'h10;
        rx_in_async = 1'b0;
        burst_left = 8'd0;
        run_idx = 0;
        sum_cond_ber_ppm = 0;
        sum_eff_ber_ppm = 0;
        sum_fsr_milli = 0;

        for (run = 0; run < MC_RUNS; run = run + 1) begin
            run_idx = run;
            rst_n = 1'b0;
            #100;
            rst_n = 1'b1;

            wait (sent_frames >= N_FRAMES);
            wait (tx_busy == 1'b0);
            repeat (600) @(posedge clk_rx);

            if (matched_bits > 0) cond_ber_ppm = (payload_bit_err * 1000000) / matched_bits;
            else cond_ber_ppm = 1000000;
            eff_ber_ppm = ((payload_bit_err + (N_FRAMES - recv_ok_frames) * 8) * 1000000) / (N_FRAMES * 8);
            fsr_milli = (recv_ok_frames * 1000) / N_FRAMES;

            sum_cond_ber_ppm = sum_cond_ber_ppm + cond_ber_ppm;
            sum_eff_ber_ppm = sum_eff_ber_ppm + eff_ber_ppm;
            sum_fsr_milli = sum_fsr_milli + fsr_milli;

            $display("[MAN_MC][RUN %0d/%0d] sent=%0d ok=%0d err=%0d flip=%0d BERc_ppm=%0d BERe_ppm=%0d FSR=%0d.%03d",
                run+1, MC_RUNS, sent_frames, recv_ok_frames, recv_err_frames, sample_flip_bits,
                cond_ber_ppm, eff_ber_ppm, fsr_milli/1000, fsr_milli%1000);
        end

        $display("[MAN_MC][AVG] BERc_ppm=%0d BERe_ppm=%0d FSR=%0d.%03d",
            sum_cond_ber_ppm/MC_RUNS, sum_eff_ber_ppm/MC_RUNS,
            (sum_fsr_milli/MC_RUNS)/1000, (sum_fsr_milli/MC_RUNS)%1000);

        #20 $finish;
    end
endmodule

