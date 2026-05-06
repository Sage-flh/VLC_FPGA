`timescale 1ns/1ps

module tb_vlc_rx_top;
    localparam OVERSAMPLE = 8;

    reg clk_rx;
    reg clk_tx;
    reg [2:0] tx_div;
    reg rst_n;
    reg trigger;
    reg [7:0] sw_data;

    wire led_tx;
    wire tx_busy;
    wire frame_start_dbg, frame_done_dbg;
    wire [7:0] tx_seq_dbg, tx_payload_dbg;

    wire [7:0] led_out;
    wire crc_ok_dbg, frame_ok_dbg, frame_err_dbg;
    wire [7:0] rx_seq_dbg, rx_payload_dbg;
    wire preamble_hit_dbg, sfd_hit_dbg, sync_fail_dbg;
    wire rx_any_err_dbg;

    integer ok_cnt, err_cnt;
    integer any_err_cnt;

    always #5 clk_rx = ~clk_rx;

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
        .frame_start_dbg(frame_start_dbg),
        .frame_done_dbg(frame_done_dbg),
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
    ) dut (
        .clk_sample(clk_rx),
        .rst_n(rst_n),
        .rx_in_async(led_tx),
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

    always @(posedge clk_rx) begin
        if (!rst_n) begin
            ok_cnt <= 0;
            err_cnt <= 0;
            any_err_cnt <= 0;
        end else begin
            if (frame_ok_dbg) ok_cnt <= ok_cnt + 1;
            if (frame_err_dbg) err_cnt <= err_cnt + 1;
            if (rx_any_err_dbg) any_err_cnt <= any_err_cnt + 1;
        end
    end

    initial begin
        $dumpfile("fpga_rx.vcd");
        $dumpvars(0, tb_vlc_rx_top);

        clk_rx = 0; clk_tx = 0; tx_div = 0;
        rst_n = 0; trigger = 0; sw_data = 8'hA5;
        #100 rst_n = 1;

        repeat(16) @(posedge clk_rx);
        @(posedge clk_tx); trigger <= 1'b1;
        @(posedge clk_tx); trigger <= 1'b0;

        wait (tx_busy == 1'b1);
        wait (tx_busy == 1'b0);
        repeat(600) @(posedge clk_rx);

        $display("[RX] led_out=0x%02h ok=%0d err=%0d rx_seq=%0d rx_payload=0x%02h", led_out, ok_cnt, err_cnt, rx_seq_dbg, rx_payload_dbg);
        $display("[RX] pre_hit=%0d sfd_hit=%0d sync_fail=%0d any_err_cnt=%0d", preamble_hit_dbg, sfd_hit_dbg, sync_fail_dbg, any_err_cnt);

        if ((ok_cnt >= 1) && (led_out == 8'hA5)) $display("[RX][PASS]");
        else $display("[RX][FAIL]");

        #20 $finish;
    end
endmodule
