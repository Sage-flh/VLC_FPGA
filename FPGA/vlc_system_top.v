module vlc_system_top #(
    parameter CMD_W            = 8,
    parameter PREAMBLE16       = 16'hAAAA,
    parameter SFD8             = 8'hD2,
    parameter TYPE8            = 8'h01,
    parameter PRE_HD_THR       = 1,
    parameter SFD_HD_THR       = 0,
    parameter OVERSAMPLE       = 8,
    parameter FILTER_LEN       = 2,
    parameter BYPASS_FRONTEND  = 0,
    parameter LOOPBACK_EN      = 0,
    parameter TX_CLK_DIV       = 4
)(
    input  wire             clk,
    input  wire             rst_n,
    input  wire             trigger,
    input  wire [CMD_W-1:0] sw_data,
    input  wire             rx_in_ext,
    output wire             tx_led,
    output wire [CMD_W-1:0] rx_led,
    output wire             tx_busy,
    output wire             crc_ok_dbg,
    output wire             frame_ok_dbg,
    output wire             frame_err_dbg,
    output wire             rx_any_err_dbg,
    output wire [7:0]       tx_seq_dbg,
    output wire [7:0]       rx_seq_dbg,
    output wire             preamble_hit_dbg,
    output wire             sfd_hit_dbg,
    output wire             sync_fail_dbg
);
    reg [$clog2(TX_CLK_DIV)-1:0] tx_div_cnt;
    reg                          tx_clk;
    wire rx_in_sel = LOOPBACK_EN ? tx_led : rx_in_ext;

    always @(negedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_div_cnt <= {($clog2(TX_CLK_DIV)){1'b0}};
            tx_clk     <= 1'b0;
        end else begin
            if (tx_div_cnt == TX_CLK_DIV-1) begin
                tx_div_cnt <= {($clog2(TX_CLK_DIV)){1'b0}};
                tx_clk     <= ~tx_clk;
            end else begin
                tx_div_cnt <= tx_div_cnt + 1'b1;
            end
        end
    end

    vlc_tx_top #(
        .CMD_W(CMD_W),
        .PREAMBLE16(PREAMBLE16),
        .SFD8(SFD8),
        .TYPE8(TYPE8)
    ) u_tx_top (
        .clk(tx_clk),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .led_tx(tx_led),
        .tx_busy(tx_busy),
        .frame_start_dbg(),
        .frame_done_dbg(),
        .tx_seq_dbg(tx_seq_dbg),
        .tx_payload_dbg()
    );

    vlc_rx_top #(
        .PAYLOAD_W(CMD_W),
        .PREAMBLE16(PREAMBLE16),
        .SFD8(SFD8),
        .TYPE8(TYPE8),
        .PRE_HD_THR(PRE_HD_THR),
        .SFD_HD_THR(SFD_HD_THR),
        .OVERSAMPLE(OVERSAMPLE),
        .FILTER_LEN(FILTER_LEN),
        .BYPASS_FRONTEND(BYPASS_FRONTEND)
    ) u_rx_top (
        .clk_sample(clk),
        .rst_n(rst_n),
        .rx_in_async(rx_in_sel),
        .led_out(rx_led),
        .crc_ok_dbg(crc_ok_dbg),
        .frame_ok_dbg(frame_ok_dbg),
        .frame_err_dbg(frame_err_dbg),
        .rx_seq_dbg(rx_seq_dbg),
        .rx_payload_dbg(),
        .preamble_hit_dbg(preamble_hit_dbg),
        .sfd_hit_dbg(sfd_hit_dbg),
        .sync_fail_dbg(sync_fail_dbg),
        .rx_any_err_dbg(rx_any_err_dbg)
    );
endmodule
