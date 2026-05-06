`timescale 1ns/1ps

module tb_np_loopback;
    parameter N_FRAMES = 200;
    parameter FLIP_PPM = 0;   // random flip probability (per 10000 coded bits)
    parameter BURST_PPM = 0;  // burst start probability (per 10000 coded bits)
    parameter BURST_LEN = 8;  // burst length (coded bits)

    reg clk;
    reg rst_n;
    reg trigger;
    reg [7:0] sw_data;

    wire tx_line_bit;
    wire tx_line_valid;
    wire tx_busy;
    wire tx_frame_start;
    wire tx_frame_done;
    wire [7:0] tx_seq;
    wire [7:0] tx_payload;

    reg ch_line_bit;
    reg ch_line_valid;
    reg [7:0] burst_left;

    wire [7:0] led_out;
    wire frame_ok_dbg;
    wire frame_err_dbg;
    wire crc_ok_dbg;
    wire [7:0] rx_seq;
    wire [7:0] rx_payload;
    wire dec_code_err_dbg;
    wire preamble_hit_dbg;
    wire sfd_hit_dbg;
    wire sync_fail_dbg;

    integer sent_frames;
    integer recv_ok_frames;
    integer recv_err_frames;
    integer payload_bit_err;
    integer matched_bits;
    integer total_payload_bits;
    integer channel_bits;
    integer channel_flip_bits;
    integer preamble_hit_cnt;
    integer sfd_hit_cnt;
    integer sync_fail_cnt;

    reg [7:0] exp_payload [0:255];
    reg [255:0] got_seq;

    integer i;
    integer trigger_gap;
    integer diff_bits;
    integer cond_ber_ppm;
    integer eff_ber_ppm;
    integer fsr_milli;
    integer rnd0;
    integer rnd1;

    np_vlc_tx_top u_tx (
        .clk(clk),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .tx_line_bit(tx_line_bit),
        .tx_line_valid(tx_line_valid),
        .tx_busy(tx_busy),
        .frame_start_dbg(tx_frame_start),
        .frame_done_dbg(tx_frame_done),
        .seq_dbg(tx_seq),
        .payload_dbg(tx_payload)
    );

    np_vlc_rx_top u_rx (
        .clk(clk),
        .rst_n(rst_n),
        .rx_line_bit(ch_line_bit),
        .rx_line_valid(ch_line_valid),
        .led_out(led_out),
        .frame_ok_dbg(frame_ok_dbg),
        .frame_err_dbg(frame_err_dbg),
        .crc_ok_dbg(crc_ok_dbg),
        .seq_dbg(rx_seq),
        .payload_dbg(rx_payload),
        .dec_code_err_dbg(dec_code_err_dbg),
        .preamble_hit_dbg(preamble_hit_dbg),
        .sfd_hit_dbg(sfd_hit_dbg),
        .sync_fail_dbg(sync_fail_dbg)
    );

    always #5 clk = ~clk;

    function integer bit_diff8;
        input [7:0] a;
        input [7:0] b;
        integer k;
        begin
            bit_diff8 = 0;
            for (k = 0; k < 8; k = k + 1) begin
                if (a[k] ^ b[k]) bit_diff8 = bit_diff8 + 1;
            end
        end
    endfunction

    // Coded-bit channel with random flips and burst errors.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ch_line_bit <= 1'b0;
            ch_line_valid <= 1'b0;
            burst_left <= 8'd0;
            channel_bits <= 0;
            channel_flip_bits <= 0;
        end else begin
            ch_line_valid <= tx_line_valid;
            if (tx_line_valid) begin
                channel_bits <= channel_bits + 1;
                ch_line_bit <= tx_line_bit;

                if (burst_left != 0) begin
                    ch_line_bit <= ~tx_line_bit;
                    burst_left <= burst_left - 8'd1;
                    channel_flip_bits <= channel_flip_bits + 1;
                end else begin
                    rnd0 = ($random & 32'h7fffffff) % 10000;
                    rnd1 = ($random & 32'h7fffffff) % 10000;
                    if (rnd0 < BURST_PPM) begin
                        burst_left <= BURST_LEN - 1;
                        ch_line_bit <= ~tx_line_bit;
                        channel_flip_bits <= channel_flip_bits + 1;
                    end else if (rnd1 < FLIP_PPM) begin
                        ch_line_bit <= ~tx_line_bit;
                        channel_flip_bits <= channel_flip_bits + 1;
                    end
                end
            end else begin
                ch_line_bit <= 1'b0;
            end
        end
    end

    // Capture expected payload per sequence.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sent_frames <= 0;
            total_payload_bits <= 0;
            for (i = 0; i < 256; i = i + 1) begin
                exp_payload[i] <= 8'h00;
            end
        end else begin
            if (tx_frame_start) begin
                exp_payload[tx_seq] <= tx_payload;
                sent_frames <= sent_frames + 1;
                total_payload_bits <= total_payload_bits + 8;
            end
        end
    end

    // Receive stats.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            recv_ok_frames <= 0;
            recv_err_frames <= 0;
            payload_bit_err <= 0;
            matched_bits <= 0;
            got_seq <= 256'd0;
            preamble_hit_cnt <= 0;
            sfd_hit_cnt <= 0;
            sync_fail_cnt <= 0;
        end else begin
            if (frame_err_dbg) recv_err_frames <= recv_err_frames + 1;
            if (preamble_hit_dbg) preamble_hit_cnt <= preamble_hit_cnt + 1;
            if (sfd_hit_dbg) sfd_hit_cnt <= sfd_hit_cnt + 1;
            if (sync_fail_dbg) sync_fail_cnt <= sync_fail_cnt + 1;
            if (frame_ok_dbg) begin
                if (!got_seq[rx_seq]) begin
                    got_seq[rx_seq] <= 1'b1;
                    recv_ok_frames <= recv_ok_frames + 1;
                    diff_bits = bit_diff8(exp_payload[rx_seq], rx_payload);
                    payload_bit_err <= payload_bit_err + diff_bits;
                    matched_bits <= matched_bits + 8;
                end
            end
        end
    end

    // Trigger stream from simulated switch input.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            trigger <= 1'b0;
            sw_data <= 8'h00;
            trigger_gap <= 0;
        end else begin
            trigger <= 1'b0;
            if ((sent_frames < N_FRAMES) && !tx_busy) begin
                if (trigger_gap == 0) begin
                    sw_data <= sw_data + 8'h1D;
                    trigger <= 1'b1;
                    trigger_gap <= 6;
                end else begin
                    trigger_gap <= trigger_gap - 1;
                end
            end
        end
    end

    initial begin
        if ((FLIP_PPM == 0) && (BURST_PPM == 0))
            $dumpfile("np_loopback_clean.vcd");
        else
            $dumpfile("np_loopback_noisy.vcd");
        $dumpvars(0, tb_np_loopback);

        clk = 1'b0;
        rst_n = 1'b0;
        trigger = 1'b0;
        sw_data = 8'h10;

        #100;
        rst_n = 1'b1;

        // Wait for send completion and Rx drain.
        wait (sent_frames >= N_FRAMES);
        wait (tx_busy == 1'b0);
        repeat (300) @(posedge clk);

        if (matched_bits > 0) begin
            cond_ber_ppm = (payload_bit_err * 1000000) / matched_bits;
        end else begin
            cond_ber_ppm = 1000000;
        end
        eff_ber_ppm = ((payload_bit_err + (N_FRAMES - recv_ok_frames) * 8) * 1000000) / (N_FRAMES * 8);
        fsr_milli = (recv_ok_frames * 1000) / N_FRAMES;

        $display("==== NP LOOPBACK RESULT ====");
        $display("N_FRAMES=%0d FLIP_PPM=%0d BURST_PPM=%0d BURST_LEN=%0d", N_FRAMES, FLIP_PPM, BURST_PPM, BURST_LEN);
        $display("sent_frames=%0d recv_ok_frames=%0d recv_err_frames=%0d", sent_frames, recv_ok_frames, recv_err_frames);
        $display("channel_bits=%0d channel_flip_bits=%0d", channel_bits, channel_flip_bits);
        $display("sync: preamble_hit=%0d sfd_hit=%0d sync_fail=%0d", preamble_hit_cnt, sfd_hit_cnt, sync_fail_cnt);
        $display("payload_bit_err=%0d matched_bits=%0d total_payload_bits=%0d", payload_bit_err, matched_bits, total_payload_bits);
        $display("FSR ~= %0d.%03d", fsr_milli/1000, fsr_milli%1000);
        $display("BER_conditional ~= %0d ppm", cond_ber_ppm);
        $display("BER_effective   ~= %0d ppm", eff_ber_ppm);
        $display("last_led_out=0x%02h crc_ok_dbg=%0d dec_code_err_dbg=%0d", led_out, crc_ok_dbg, dec_code_err_dbg);

        if (recv_ok_frames > (N_FRAMES/2)) begin
            $display("[NP_LOOPBACK][PASS]");
        end else begin
            $display("[NP_LOOPBACK][WARN] low frame success in current channel setting");
        end

        #20;
        $finish;
    end
endmodule
