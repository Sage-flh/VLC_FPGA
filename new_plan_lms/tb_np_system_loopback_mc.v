`timescale 1ns/1ps

module tb_np_system_loopback_mc;
    parameter N_FRAMES   = 200;
    parameter MC_RUNS    = 10;
    parameter OVERSAMPLE = 8;
    parameter EQ_ENABLE  = 1;
    parameter EQ_ADAPT_ENABLE = 1;
    parameter signed EQ_W0_INIT = 64;
    parameter signed EQ_W1_INIT = 0;
    parameter signed EQ_W2_INIT = 0;
    parameter EQ_ADAPT_DECIM = 16;
    parameter LMS_TRAIN_SYMS = 2048;
    parameter ALIGN_FRAMES = 6;
    parameter TRAIN_FRAMES = 24;
    parameter FLIP_PPM   = 6;  // per 10000 sample clocks
    parameter BURST_PPM  = 3;  // per 10000 sample clocks
    parameter BURST_LEN  = 4;  // sample clocks
    parameter signed ISI_A0 = 64;
    parameter signed ISI_A1 = 28;
    parameter signed ISI_A2 = 12;
    parameter SNR_DB     = 10;
    parameter USE_AWGN   = 0;
    localparam integer ISI_DEN = (((ISI_A0 < 0) ? -ISI_A0 : ISI_A0) +
                                  ((ISI_A1 < 0) ? -ISI_A1 : ISI_A1) +
                                  ((ISI_A2 < 0) ? -ISI_A2 : ISI_A2));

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
    reg signed [7:0] ch_soft;
    reg [7:0] burst_left;
    reg ch_led_base;
    reg signed [7:0] x0;
    reg signed [7:0] x1;
    reg signed [7:0] x2;
    reg signed [15:0] isi_acc;
    integer rnd0;
    integer rnd1;
    integer seed0;
    integer seed1;
    integer gsum;
    integer k;
    integer sigma_now;
    integer noise_i;
    integer soft_i;

    wire [7:0] led_out;
    wire frame_ok_dbg, frame_err_dbg, crc_ok_dbg;
    wire [7:0] rx_seq, rx_payload;
    wire dec_code_err_dbg, preamble_hit_dbg, sfd_hit_dbg, sync_fail_dbg, rx_any_err_dbg;
    wire signed [7:0] osr_metric_dbg;
    wire signed [15:0] eq_metric_dbg;
    wire eq_bit_dbg;
    wire signed [11:0] eq_w0_dbg, eq_w1_dbg, eq_w2_dbg;

    integer sent_frames, recv_ok_frames, recv_err_frames;
    integer recv_ok_eval_frames;
    integer payload_bit_err, matched_bits, total_payload_bits;
    integer sample_flip_bits, sample_bits;
    integer pre_hit_cnt, sfd_hit_cnt, sync_fail_cnt;
    reg [255:0] got_seq;
    reg [7:0] exp_payload [0:255];
    integer i, trigger_gap, diff_bits;
    integer cond_ber_ppm, eff_ber_ppm, fsr_milli;
    integer run_idx;
    integer run;
    integer sum_cond_ber_ppm, sum_eff_ber_ppm, sum_fsr_milli;
    integer eval_frames;
    reg [3:0] ext_cnt;
    reg signed [15:0] ext_acc;
    reg signed [7:0] ext_metric;
    reg ext_metric_valid;
    reg lms_ref_valid;
    reg lms_ref_bit;
    reg tx_bit_s0, tx_bit_s1;
    reg tx_valid_s0, tx_valid_s1;
    reg tx_frame_s0, tx_frame_s1;
    reg tx_frame_prev;
    reg ref_sym_bit_hold;
    reg ref_sym_valid_hold;
    integer tx_frame_seen_rx;
    integer lms_train_cnt;
    reg align_done;
    reg [3:0] best_phase;
    reg ref_invert;
    reg signed [31:0] corr_phase [0:OVERSAMPLE-1];
    integer p;
    integer cabs;
    integer best_abs;

    function integer sigma_lut;
        input integer snr_db;
        begin
            case (snr_db)
                0:  sigma_lut = 64;
                2:  sigma_lut = 51;
                4:  sigma_lut = 40;
                6:  sigma_lut = 32;
                8:  sigma_lut = 25;
                10: sigma_lut = 20;
                12: sigma_lut = 16;
                14: sigma_lut = 13;
                16: sigma_lut = 10;
                18: sigma_lut = 8;
                20: sigma_lut = 6;
                default: sigma_lut = 20;
            endcase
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
        .BYPASS_OVERSAMP(0),
        .EQ_ENABLE(EQ_ENABLE),
        .EQ_ADAPT_ENABLE(EQ_ADAPT_ENABLE),
        .EQ_W0_INIT(EQ_W0_INIT),
        .EQ_W1_INIT(EQ_W1_INIT),
        .EQ_W2_INIT(EQ_W2_INIT),
        .EQ_ADAPT_DECIM(EQ_ADAPT_DECIM),
        .USE_EXT_METRIC_EQ(1)
    ) u_rx (
        .clk_sample(clk_rx),
        .rst_n(rst_n),
        .rx_in_async(ch_led),
        .ext_metric_in(ext_metric),
        .ext_metric_valid(ext_metric_valid),
        .lms_ref_valid(lms_ref_valid),
        .lms_ref_bit(lms_ref_bit),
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
        .rx_any_err_dbg(rx_any_err_dbg),
        .osr_metric_dbg(osr_metric_dbg),
        .eq_metric_dbg(eq_metric_dbg),
        .eq_bit_dbg(eq_bit_dbg),
        .eq_w0_dbg(eq_w0_dbg),
        .eq_w1_dbg(eq_w1_dbg),
        .eq_w2_dbg(eq_w2_dbg)
    );

    always #5  clk_rx = ~clk_rx;  // 100MHz sample clock
    always #40 clk_tx = ~clk_tx;  // 12.5MHz bit clock => 8x oversampling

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

    // Sample-domain channel: OOK + optional AWGN + ISI + random sample flips/bursts.
    always @(posedge clk_rx or negedge rst_n) begin
        if (!rst_n) begin
            ch_led <= 1'b0;
            ch_soft <= 8'sd0;
            ch_led_base <= 1'b0;
            x0 <= -8'sd64;
            x1 <= -8'sd64;
            x2 <= -8'sd64;
            isi_acc <= -16'sd64;
            burst_left <= 8'd0;
            sample_bits <= 0;
            sample_flip_bits <= 0;
            seed0 <= 32'h13572468 + run_idx * 32'h101;
            seed1 <= 32'h24681357 + run_idx * 32'h233;
            ext_cnt <= 4'd0;
            ext_acc <= 16'sd0;
            ext_metric <= 8'sd0;
            ext_metric_valid <= 1'b0;
            lms_ref_valid <= 1'b0;
            lms_ref_bit <= 1'b0;
            tx_bit_s0 <= 1'b0;
            tx_bit_s1 <= 1'b0;
            tx_valid_s0 <= 1'b0;
            tx_valid_s1 <= 1'b0;
            tx_frame_s0 <= 1'b0;
            tx_frame_s1 <= 1'b0;
            tx_frame_prev <= 1'b0;
            ref_sym_bit_hold <= 1'b0;
            ref_sym_valid_hold <= 1'b0;
            tx_frame_seen_rx <= 0;
            lms_train_cnt <= 0;
            align_done <= 1'b0;
            best_phase <= OVERSAMPLE/2;
            ref_invert <= 1'b0;
            for (p = 0; p < OVERSAMPLE; p = p + 1)
                corr_phase[p] <= 0;
            sigma_now <= 20;
        end else begin
            sample_bits <= sample_bits + 1;
            x2 <= x1;
            x1 <= x0;
            x0 <= led_tx ? 8'sd64 : -8'sd64;
            isi_acc <= ISI_A0 * x0 + ISI_A1 * x1 + ISI_A2 * x2;
            sigma_now = sigma_lut(SNR_DB);
            if (USE_AWGN != 0) begin
                gsum = 0;
                for (k = 0; k < 12; k = k + 1)
                    gsum = gsum + ($random(seed0) & 32'hff);
                gsum = gsum - 12*128;
                noise_i = (gsum * sigma_now) >>> 8;
            end else begin
                noise_i = 0;
            end

            if (ISI_DEN != 0) soft_i = (isi_acc / ISI_DEN) + noise_i;
            else soft_i = (isi_acc >>> 6) + noise_i;
            if (soft_i > 127) soft_i = 127;
            if (soft_i < -128) soft_i = -128;

            ch_led_base <= (soft_i >= 0);
            ch_led <= (soft_i >= 0);
            ch_soft <= soft_i[7:0];
            ext_metric_valid <= 1'b0;
            lms_ref_valid <= 1'b0;

            // Sync TX-domain debug signals into RX sample clock domain.
            tx_bit_s0 <= tx_code_bit;
            tx_bit_s1 <= tx_bit_s0;
            tx_valid_s0 <= tx_code_valid;
            tx_valid_s1 <= tx_valid_s0;
            tx_frame_s0 <= tx_frame_start;
            tx_frame_s1 <= tx_frame_s0;
            tx_frame_prev <= tx_frame_s1;
            if (tx_frame_s1 && !tx_frame_prev)
                tx_frame_seen_rx <= tx_frame_seen_rx + 1;

            if ((tx_frame_seen_rx < ALIGN_FRAMES) && tx_valid_s1) begin
                if (tx_bit_s1)
                    corr_phase[ext_cnt] <= corr_phase[ext_cnt] + ch_soft;
                else
                    corr_phase[ext_cnt] <= corr_phase[ext_cnt] - ch_soft;
            end

            if (!align_done && (tx_frame_seen_rx >= ALIGN_FRAMES)) begin
                best_abs = -1;
                best_phase <= OVERSAMPLE/2;
                ref_invert <= 1'b0;
                for (p = 0; p < OVERSAMPLE; p = p + 1) begin
                    cabs = corr_phase[p][31] ? -corr_phase[p] : corr_phase[p];
                    if (cabs > best_abs) begin
                        best_abs = cabs;
                        best_phase <= p[3:0];
                        // corr<0 means reference polarity should be inverted.
                        ref_invert <= corr_phase[p][31];
                    end
                end
                align_done <= 1'b1;
            end

            if (burst_left != 0) begin
                ch_led <= ~ch_led_base;
                ch_soft <= -soft_i[7:0];
                burst_left <= burst_left - 8'd1;
                sample_flip_bits <= sample_flip_bits + 1;
            end else begin
                rnd0 = ($random(seed0) & 32'h7fffffff) % 10000;
                rnd1 = ($random(seed1) & 32'h7fffffff) % 10000;
                if (rnd0 < BURST_PPM) begin
                    burst_left <= BURST_LEN - 1;
                    ch_led <= ~ch_led_base;
                    ch_soft <= -soft_i[7:0];
                    sample_flip_bits <= sample_flip_bits + 1;
                end else if (rnd1 < FLIP_PPM) begin
                    ch_led <= ~ch_led_base;
                    ch_soft <= -soft_i[7:0];
                    sample_flip_bits <= sample_flip_bits + 1;
                end
            end

            // Symbol-rate soft metric for LMS path (pre-slicer information).
            // Sample TX reference near symbol center, then output at symbol boundary.
            if (ext_cnt == best_phase) begin
                ref_sym_bit_hold <= tx_bit_s1 ^ ref_invert;
                ref_sym_valid_hold <= tx_valid_s1;
            end
            ext_acc <= ext_acc + ch_soft;
            if (ext_cnt == OVERSAMPLE-1) begin
                ext_metric <= ext_acc[15:3];
                ext_metric_valid <= 1'b1;
                if (align_done &&
                    (tx_frame_seen_rx < TRAIN_FRAMES) &&
                    (lms_train_cnt < LMS_TRAIN_SYMS) &&
                    ref_sym_valid_hold) begin
                    lms_ref_valid <= 1'b1;
                    lms_ref_bit <= ref_sym_bit_hold;
                    lms_train_cnt <= lms_train_cnt + 1;
                end
                ext_cnt <= 4'd0;
                ext_acc <= 16'sd0;
            end else begin
                ext_cnt <= ext_cnt + 4'd1;
            end
        end
    end

    always @(posedge clk_tx or negedge rst_n) begin
        if (!rst_n) begin
            sent_frames <= 0;
            total_payload_bits <= 0;
            for (i = 0; i < 256; i = i + 1) exp_payload[i] <= 8'h00;
        end else begin
            if (tx_frame_start) begin
                sent_frames <= sent_frames + 1;
                exp_payload[tx_seq] <= tx_payload;
                total_payload_bits <= total_payload_bits + 8;
            end
        end
    end

    always @(posedge clk_rx or negedge rst_n) begin
        if (!rst_n) begin
            recv_ok_frames <= 0;
            recv_ok_eval_frames <= 0;
            recv_err_frames <= 0;
            payload_bit_err <= 0;
            matched_bits <= 0;
            got_seq <= 256'd0;
            pre_hit_cnt <= 0;
            sfd_hit_cnt <= 0;
            sync_fail_cnt <= 0;
        end else begin
            if (preamble_hit_dbg) pre_hit_cnt <= pre_hit_cnt + 1;
            if (sfd_hit_dbg) sfd_hit_cnt <= sfd_hit_cnt + 1;
            if (sync_fail_dbg) sync_fail_cnt <= sync_fail_cnt + 1;
            if (frame_err_dbg) recv_err_frames <= recv_err_frames + 1;
            if (frame_ok_dbg && !got_seq[rx_seq]) begin
                got_seq[rx_seq] <= 1'b1;
                recv_ok_frames <= recv_ok_frames + 1;
                if ((rx_seq >= TRAIN_FRAMES) && (rx_seq < N_FRAMES)) begin
                    recv_ok_eval_frames <= recv_ok_eval_frames + 1;
                    diff_bits = bit_diff8(exp_payload[rx_seq], rx_payload);
                    payload_bit_err <= payload_bit_err + diff_bits;
                    matched_bits <= matched_bits + 8;
                end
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
        $dumpfile("np_system_loopback_mc.vcd");
        $dumpvars(0, tb_np_system_loopback_mc);

        clk_rx = 1'b0;
        clk_tx = 1'b0;
        rst_n = 1'b0;
        trigger = 1'b0;
        sw_data = 8'h11;
        ch_led = 1'b0;
        burst_left = 0;
        run_idx = 0;
        sum_cond_ber_ppm = 0;
        sum_eff_ber_ppm = 0;
        sum_fsr_milli = 0;
        eval_frames = N_FRAMES - TRAIN_FRAMES;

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
            if (eval_frames > 0) begin
                eff_ber_ppm = ((payload_bit_err + (eval_frames - recv_ok_eval_frames) * 8) * 1000000) / (eval_frames * 8);
                fsr_milli = (recv_ok_eval_frames * 1000) / eval_frames;
            end else begin
                eff_ber_ppm = 1000000;
                fsr_milli = 0;
            end

            sum_cond_ber_ppm = sum_cond_ber_ppm + cond_ber_ppm;
            sum_eff_ber_ppm = sum_eff_ber_ppm + eff_ber_ppm;
            sum_fsr_milli = sum_fsr_milli + fsr_milli;

            $display("[NP_LMS_MC][RUN %0d/%0d] EQ=%0d sent=%0d ok_all=%0d ok_eval=%0d err=%0d flip=%0d BERc_ppm=%0d BERe_ppm=%0d FSR=%0d.%03d",
                run+1, MC_RUNS, EQ_ENABLE, sent_frames, recv_ok_frames, recv_ok_eval_frames, recv_err_frames, sample_flip_bits,
                cond_ber_ppm, eff_ber_ppm, fsr_milli/1000, fsr_milli%1000);
        end

        $display("[NP_LMS_MC][AVG] EQ=%0d BERc_ppm=%0d BERe_ppm=%0d FSR=%0d.%03d",
            EQ_ENABLE,
            sum_cond_ber_ppm/MC_RUNS, sum_eff_ber_ppm/MC_RUNS,
            (sum_fsr_milli/MC_RUNS)/1000, (sum_fsr_milli/MC_RUNS)%1000);

        #20;
        $finish;
    end
endmodule
