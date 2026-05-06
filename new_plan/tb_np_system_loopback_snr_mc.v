`timescale 1ns/1ps

module tb_np_system_loopback_snr_mc;
    parameter N_FRAMES   = 200;
    parameter MC_RUNS    = 10;
    parameter OVERSAMPLE = 8;
    parameter SNR_DB     = 10;
    parameter USE_ISI    = 0;
    parameter USE_BURST  = 0;
    parameter DUMP_VCD   = 0;
    parameter BURST_START_PPM = 8;   // ~= 8e-4 per sample
    parameter BURST_LEN_MIN = 8;
    parameter BURST_LEN_MAX = 40;
    parameter BURST_SIGMA = 96;
    parameter signed ISI_A0 = 64;
    parameter signed ISI_A1 = 18;
    parameter signed ISI_A2 = 6;
    parameter SIGMA_SCALE_X100 = 85; // calibration factor, 100=1.00

    reg clk_rx;
    reg clk_tx;
    reg rst_n;
    reg trigger;
    reg [7:0] sw_data;

    wire tx_code_bit;
    wire tx_code_valid;
    wire tx_busy;
    wire tx_frame_start;
    wire tx_frame_done;
    wire [7:0] tx_seq;
    wire [7:0] tx_payload;
    wire led_tx;

    reg ch_led;
    integer seed0;
    integer seed1;
    integer gsum;
    integer k;
    integer sigma_now;
    integer noise_i;
    integer soft_i;
    integer burst_noise_i;
    integer burst_len_rand;
    integer burst_rand;
    reg [7:0] burst_left;
    reg signed [7:0] x0, x1, x2;
    reg signed [15:0] isi_acc;

    wire [7:0] led_out;
    wire frame_ok_dbg, frame_err_dbg, crc_ok_dbg;
    wire [7:0] rx_seq, rx_payload;
    wire dec_code_err_dbg, preamble_hit_dbg, sfd_hit_dbg, sync_fail_dbg, rx_any_err_dbg;

    integer sent_frames, recv_ok_frames, recv_err_frames;
    integer payload_bit_err, matched_bits, total_payload_bits;
    integer sample_bits;
    reg [255:0] got_seq;
    reg [7:0] exp_payload [0:255];
    integer i, trigger_gap, diff_bits;
    integer cond_ber_ppm, eff_ber_ppm, fsr_milli;
    integer run_idx;
    integer run;
    integer sum_cond_ber_ppm, sum_eff_ber_ppm, sum_fsr_milli;

    function integer sigma_from_ebn0;
        input integer ebn0_db;
        real amp;
        real p_avg;
        real sps;
        real code_rate;
        real ebn0_lin;
        real eb;
        real sigma_r;
        begin
            // Match MATLAB logic approximately:
            // sigma^2 = Eb / (2*EbN0), Eb = P_avg * samples_per_info_bit
            amp = 64.0;
            p_avg = amp * amp;      // bipolar +-64 => average power ~64^2
            sps = 8.0;
            code_rate = 2.0/3.0;    // 4B6B
            ebn0_lin = 10.0 ** (ebn0_db / 10.0);
            eb = p_avg * (sps / code_rate);
            sigma_r = $sqrt(eb / (2.0 * ebn0_lin));
            sigma_from_ebn0 = $rtoi(sigma_r);
            if (sigma_from_ebn0 < 1) sigma_from_ebn0 = 1;
        end
    endfunction

    np_vlc_tx_top_cont u_tx (
        .clk(clk_tx),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .tx_line_bit(tx_code_bit),
        .tx_line_valid(tx_code_valid),
        .led_tx(led_tx),
        .tx_busy(tx_busy),
        .frame_start_dbg(tx_frame_start),
        .frame_done_dbg(tx_frame_done),
        .seq_dbg(tx_seq),
        .payload_dbg(tx_payload)
    );

    np_vlc_rx_top_osr #(
        .OVERSAMPLE(OVERSAMPLE),
        .FILTER_LEN(2),
        .PRE_HD_THR(1),
        .SFD_HD_THR(0),
        .BYPASS_FRONTEND(0),
        .BYPASS_OVERSAMP(0)
    ) u_rx (
        .clk_sample(clk_rx),
        .rst_n(rst_n),
        .rx_in_async(ch_led),
        .led_out(led_out),
        .frame_ok_dbg(frame_ok_dbg),
        .frame_err_dbg(frame_err_dbg),
        .crc_ok_dbg(crc_ok_dbg),
        .seq_dbg(rx_seq),
        .payload_dbg(rx_payload),
        .dec_code_err_dbg(dec_code_err_dbg),
        .preamble_hit_dbg(preamble_hit_dbg),
        .sfd_hit_dbg(sfd_hit_dbg),
        .sync_fail_dbg(sync_fail_dbg),
        .rx_any_err_dbg(rx_any_err_dbg)
    );

    always #5  clk_rx = ~clk_rx;  // 100MHz sample clock
    always #40 clk_tx = ~clk_tx;  // 12.5MHz bit clock => 8x oversampling

    function integer bit_diff8;
        input [7:0] a;
        input [7:0] b;
        integer m;
        begin
            bit_diff8 = 0;
            for (m = 0; m < 8; m = m + 1)
                if (a[m] ^ b[m]) bit_diff8 = bit_diff8 + 1;
        end
    endfunction

    // Sample-domain AWGN-like injection (CLT Gaussian approximation).
    always @(posedge clk_rx or negedge rst_n) begin
        if (!rst_n) begin
            ch_led <= 1'b0;
            sample_bits <= 0;
            sigma_now <= 20;
            seed0 <= 32'h13572468 + run_idx * 32'h101;
            seed1 <= 32'h24681357 + run_idx * 32'h233;
            burst_left <= 8'd0;
            x0 <= -8'sd64;
            x1 <= -8'sd64;
            x2 <= -8'sd64;
            isi_acc <= -16'sd64;
        end else begin
            sample_bits <= sample_bits + 1;
            sigma_now <= sigma_from_ebn0(SNR_DB);

            gsum = 0;
            for (k = 0; k < 12; k = k + 1)
                gsum = gsum + ($random(seed0) & 32'hff); // 0..255
            gsum = gsum - 12*128; // ~N(0, 256^2)
            noise_i = (gsum * sigma_now * SIGMA_SCALE_X100) / (256 * 100);

            x2 <= x1;
            x1 <= x0;
            x0 <= led_tx ? 8'sd64 : -8'sd64;

            if (USE_ISI != 0) begin
                isi_acc <= ISI_A0 * x0 + ISI_A1 * x1 + ISI_A2 * x2;
                soft_i = (isi_acc >>> 6) + noise_i;
            end else begin
                soft_i = (led_tx ? 64 : -64) + noise_i;
            end

            burst_noise_i = 0;
            if (USE_BURST != 0) begin
                if (burst_left != 0) begin
                    burst_left <= burst_left - 8'd1;
                    gsum = 0;
                    for (k = 0; k < 12; k = k + 1)
                        gsum = gsum + ($random(seed1) & 32'hff);
                    gsum = gsum - 12*128;
                    burst_noise_i = (gsum * BURST_SIGMA) >>> 8;
                end else begin
                    burst_rand = ($random(seed1) & 32'h7fffffff) % 10000;
                    if (burst_rand < BURST_START_PPM) begin
                        burst_len_rand = BURST_LEN_MIN + (($random(seed1) & 32'h7fffffff) % (BURST_LEN_MAX - BURST_LEN_MIN + 1));
                        burst_left <= burst_len_rand[7:0];
                    end
                end
            end

            soft_i = soft_i + burst_noise_i;
            ch_led <= (soft_i >= 0);
        end
    end

    always @(posedge clk_tx or negedge rst_n) begin
        if (!rst_n) begin
            sent_frames <= 0;
            total_payload_bits <= 0;
            for (i = 0; i < 256; i = i + 1) exp_payload[i] <= 8'h00;
        end else if (tx_frame_start) begin
            sent_frames <= sent_frames + 1;
            exp_payload[tx_seq] <= tx_payload;
            total_payload_bits <= total_payload_bits + 8;
        end
    end

    always @(posedge clk_rx or negedge rst_n) begin
        if (!rst_n) begin
            recv_ok_frames <= 0;
            recv_err_frames <= 0;
            payload_bit_err <= 0;
            matched_bits <= 0;
            got_seq <= 256'd0;
        end else begin
            if (frame_err_dbg) recv_err_frames <= recv_err_frames + 1;
            if (frame_ok_dbg && !got_seq[rx_seq]) begin
                got_seq[rx_seq] <= 1'b1;
                recv_ok_frames <= recv_ok_frames + 1;
                diff_bits = bit_diff8(exp_payload[rx_seq], rx_payload);
                payload_bit_err <= payload_bit_err + diff_bits;
                matched_bits <= matched_bits + 8;
            end
        end
    end

    always @(posedge clk_tx or negedge rst_n) begin
        if (!rst_n) begin
            trigger <= 1'b0;
            sw_data <= 8'h11;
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
        if (DUMP_VCD != 0) begin
            $dumpfile("np_system_loopback_snr_mc.vcd");
            $dumpvars(0, tb_np_system_loopback_snr_mc);
        end

        clk_rx = 1'b0;
        clk_tx = 1'b0;
        rst_n = 1'b0;
        trigger = 1'b0;
        sw_data = 8'h11;
        ch_led = 1'b0;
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
            repeat (500) @(posedge clk_rx);

            if (matched_bits > 0) cond_ber_ppm = (payload_bit_err * 1000000) / matched_bits;
            else cond_ber_ppm = 1000000;
            eff_ber_ppm = ((payload_bit_err + (N_FRAMES - recv_ok_frames) * 8) * 1000000) / (N_FRAMES * 8);
            fsr_milli = (recv_ok_frames * 1000) / N_FRAMES;

            sum_cond_ber_ppm = sum_cond_ber_ppm + cond_ber_ppm;
            sum_eff_ber_ppm = sum_eff_ber_ppm + eff_ber_ppm;
            sum_fsr_milli = sum_fsr_milli + fsr_milli;
        end

        $display("[NP_SNR_MC][AVG] SNR_DB=%0d BERc_ppm=%0d BERe_ppm=%0d FSR=%0d.%03d",
            SNR_DB, sum_cond_ber_ppm/MC_RUNS, sum_eff_ber_ppm/MC_RUNS,
            (sum_fsr_milli/MC_RUNS)/1000, (sum_fsr_milli/MC_RUNS)%1000);

        #20;
        $finish;
    end
endmodule
