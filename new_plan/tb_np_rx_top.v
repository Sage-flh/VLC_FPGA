`timescale 1ns/1ps

module tb_np_rx_top;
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
    integer code_idx_in_frame;
    integer frame_idx;
    reg inject_active;

    wire [7:0] led_out;
    wire frame_ok_dbg;
    wire frame_err_dbg;
    wire crc_ok_dbg;
    wire [7:0] seq_dbg;
    wire [7:0] payload_dbg;
    wire dec_code_err_dbg;
    wire preamble_hit_dbg;
    wire sfd_hit_dbg;
    wire sync_fail_dbg;

    integer ok_cnt;
    integer err_cnt;
    integer inj_cnt;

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
        .seq_dbg(seq_dbg),
        .payload_dbg(payload_dbg),
        .dec_code_err_dbg(dec_code_err_dbg),
        .preamble_hit_dbg(preamble_hit_dbg),
        .sfd_hit_dbg(sfd_hit_dbg),
        .sync_fail_dbg(sync_fail_dbg)
    );

    always #5 clk = ~clk;

    // Channel: frame0 clean; frame1 inject a short burst so it should fail.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ch_line_bit <= 1'b0;
            ch_line_valid <= 1'b0;
            code_idx_in_frame <= 0;
            inj_cnt <= 0;
            inject_active <= 1'b0;
        end else begin
            if (tx_frame_start) begin
                inject_active <= (tx_seq == 8'h01);
                code_idx_in_frame <= 0;
            end
            if (tx_frame_done)  inject_active <= 1'b0;
            ch_line_valid <= tx_line_valid;
            if (tx_line_valid) begin
                if (inject_active && (code_idx_in_frame >= 72) && (code_idx_in_frame < 96)) begin
                    ch_line_bit <= ~tx_line_bit;
                    inj_cnt <= inj_cnt + 1;
                end else begin
                    ch_line_bit <= tx_line_bit;
                end
                code_idx_in_frame <= code_idx_in_frame + 1;
            end else begin
                ch_line_bit <= 1'b0;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            frame_idx <= 0;
            ok_cnt <= 0;
            err_cnt <= 0;
        end else begin
            if (tx_frame_start) begin
                frame_idx <= frame_idx + 1;
                $display("[NP_RX_TB] tx_frame_start frame_idx_next=%0d tx_seq=%0d tx_payload=0x%02h t=%0t",
                    frame_idx + 1, tx_seq, tx_payload, $time);
            end
            if (frame_ok_dbg) ok_cnt <= ok_cnt + 1;
            if (frame_err_dbg) err_cnt <= err_cnt + 1;
        end
    end

    task fire_trigger_with_data;
        input [7:0] data;
        begin
            wait (!tx_busy);
            @(posedge clk);
            sw_data <= data;
            trigger <= 1'b1;
            @(posedge clk);
            trigger <= 1'b0;
        end
    endtask

    initial begin
        $dumpfile("np_rx.vcd");
        $dumpvars(0, tb_np_rx_top);

        clk = 1'b0;
        rst_n = 1'b0;
        trigger = 1'b0;
        sw_data = 8'h00;

        #40;
        rst_n = 1'b1;
        repeat(10) @(posedge clk);

        fire_trigger_with_data(8'hA5); // clean frame
        wait (tx_frame_done);
        repeat(20) @(posedge clk);

        fire_trigger_with_data(8'h3C); // corrupted in channel
        wait (tx_frame_done);
        repeat(120) @(posedge clk);

        $display("[NP_RX] ok_cnt=%0d err_cnt=%0d inj_cnt=%0d led_out=0x%02h seq_dbg=%0d payload_dbg=0x%02h crc_ok=%0d dec_err=%0d",
            ok_cnt, err_cnt, inj_cnt, led_out, seq_dbg, payload_dbg, crc_ok_dbg, dec_code_err_dbg);

        if ((ok_cnt == 1) && (inj_cnt > 0) && (led_out == 8'hA5)) begin
            $display("[NP_RX][PASS]");
        end else begin
            $display("[NP_RX][FAIL]");
        end

        #20;
        $finish;
    end
endmodule
