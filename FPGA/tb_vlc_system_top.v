`timescale 1ns/1ps

module tb_vlc_system_top;
    reg        clk;
    reg        rst_n;
    reg        trigger;
    reg [7:0]  sw_data;
    reg        rx_in_ext;

    wire       tx_led;
    wire [7:0] rx_led;
    wire       tx_busy;
    wire       crc_ok_dbg;
    wire       frame_ok_dbg;
    wire       frame_err_dbg;
    wire [7:0] tx_seq_dbg;
    wire [7:0] rx_seq_dbg;
    wire       preamble_hit_dbg;
    wire       sfd_hit_dbg;
    wire       sync_fail_dbg;
    wire       rx_any_err_dbg;
    wire       tx_clk_dbg    = dut.tx_clk;
    wire       half_valid_dbg = dut.u_rx_top.half_valid;

    reg seen_crc_ok;
    reg seen_frame_ok;
    reg seen_frame_err;

    // 100MHz system clock
    always #5 clk = ~clk;

    vlc_system_top #(
        .CMD_W(8),
        .PREAMBLE16(16'hAAAA),
        .SFD8(8'hD2),
        .TYPE8(8'h01),
        .PRE_HD_THR(1),
        .SFD_HD_THR(0),
        .OVERSAMPLE(8),
        .FILTER_LEN(1),
        .BYPASS_FRONTEND(1),
        .LOOPBACK_EN(1),
        .TX_CLK_DIV(4)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .rx_in_ext(rx_in_ext),
        .tx_led(tx_led),
        .rx_led(rx_led),
        .tx_busy(tx_busy),
        .crc_ok_dbg(crc_ok_dbg),
        .frame_ok_dbg(frame_ok_dbg),
        .frame_err_dbg(frame_err_dbg),
        .tx_seq_dbg(tx_seq_dbg),
        .rx_seq_dbg(rx_seq_dbg),
        .preamble_hit_dbg(preamble_hit_dbg),
        .sfd_hit_dbg(sfd_hit_dbg),
        .sync_fail_dbg(sync_fail_dbg),
        .rx_any_err_dbg(rx_any_err_dbg)
    );

    always @(posedge clk) begin
        if (!rst_n) begin
            seen_crc_ok    <= 1'b0;
            seen_frame_ok  <= 1'b0;
            seen_frame_err <= 1'b0;
        end else begin
            if (crc_ok_dbg)    seen_crc_ok    <= 1'b1;
            if (frame_ok_dbg)  seen_frame_ok  <= 1'b1;
            if (frame_err_dbg) seen_frame_err <= 1'b1;
        end
    end

    initial begin
        $dumpfile("sys.vcd");
        $dumpvars(0, tb_vlc_system_top);

        clk       = 1'b0;
        rst_n     = 1'b0;
        trigger   = 1'b0;
        sw_data   = 8'hA5;
        rx_in_ext = 1'b0;

        #100;
        rst_n = 1'b1;
        repeat (30) @(posedge clk);
        wait (half_valid_dbg == 1'b1);
        @(posedge clk);

        // trigger one command
        @(posedge tx_clk_dbg);
        trigger <= 1'b1;
        repeat (4) @(posedge tx_clk_dbg);
        trigger <= 1'b0;

        wait (tx_busy == 1'b1);
        wait (tx_busy == 1'b0);
        repeat (300) @(posedge clk);

        $display("[SYSTEM] rx_led=0x%02h expected=0x%02h", rx_led, sw_data);
        $display("[SYSTEM] seen_crc_ok=%0d seen_frame_ok=%0d seen_frame_err=%0d",
                 seen_crc_ok, seen_frame_ok, seen_frame_err);

        if ((rx_led == sw_data) && seen_crc_ok && seen_frame_ok) begin
            $display("[SYSTEM][PASS]");
        end else begin
            $display("[SYSTEM][FAIL]");
        end

        #20;
        $finish;
    end

    // Timeout guard
    initial begin
        #200000;
        $display("[SYSTEM][TIMEOUT]");
        $finish;
    end
endmodule
