module vlc_rx_top #(
    parameter PAYLOAD_W       = 8,
    parameter PREAMBLE16      = 16'hAAAA,
    parameter SFD8            = 8'hD2,
    parameter TYPE8           = 8'h01,
    parameter PRE_HD_THR      = 1,
    parameter SFD_HD_THR      = 0,
    parameter OVERSAMPLE      = 8,
    parameter FILTER_LEN      = 2,
    parameter BYPASS_FRONTEND = 0
)(
    input  wire                 clk_sample,
    input  wire                 rst_n,
    input  wire                 rx_in_async,
    output wire [PAYLOAD_W-1:0] led_out,
    output wire                 crc_ok_dbg,
    output wire                 frame_ok_dbg,
    output wire                 frame_err_dbg,
    output wire [7:0]           rx_seq_dbg,
    output wire [PAYLOAD_W-1:0] rx_payload_dbg,
    output wire                 preamble_hit_dbg,
    output wire                 sfd_hit_dbg,
    output wire                 sync_fail_dbg,
    output wire                 rx_any_err_dbg
);
    wire rx_sync;
    wire rx_sync_fe;
    wire half_bit, half_valid;
    wire bit_out, bit_valid, code_err;
    wire payload_valid;
    wire [PAYLOAD_W-1:0] payload_data;
    wire [7:0] seq_data;
    wire crc_ok, frame_ok, frame_err;
    wire preamble_hit, sfd_hit, sync_fail;

    generate
        if (BYPASS_FRONTEND) begin : g_bypass_frontend
            assign rx_sync = rx_in_async;
        end else begin : g_use_frontend
            rx_frontend_sync #(
                .FILTER_LEN(FILTER_LEN)
            ) u_rx_frontend_sync (
                .clk(clk_sample),
                .rst_n(rst_n),
                .rx_in_async(rx_in_async),
                .rx_sync(rx_sync_fe)
            );
            assign rx_sync = rx_sync_fe;
        end
    endgenerate

    oversample_vote #(
        .OVERSAMPLE(OVERSAMPLE)
    ) u_oversample_vote (
        .clk(clk_sample),
        .rst_n(rst_n),
        .sample_in(rx_sync),
        .half_bit(half_bit),
        .half_valid(half_valid)
    );

    manchester_dec u_manchester_dec (
        .clk(clk_sample),
        .rst_n(rst_n),
        .half_bit(half_bit),
        .half_valid(half_valid),
        .bit_out(bit_out),
        .bit_valid(bit_valid),
        .code_err(code_err)
    );

    frame_parser_rx #(
        .PAYLOAD_W(PAYLOAD_W),
        .PREAMBLE16(PREAMBLE16),
        .SFD8(SFD8),
        .TYPE8(TYPE8),
        .PRE_HD_THR(PRE_HD_THR),
        .SFD_HD_THR(SFD_HD_THR)
    ) u_frame_parser_rx (
        .clk(clk_sample),
        .rst_n(rst_n),
        .bit_in(bit_out),
        .bit_valid(bit_valid),
        .code_err(code_err),
        .payload_valid(payload_valid),
        .payload_data(payload_data),
        .seq_data(seq_data),
        .crc_ok(crc_ok),
        .frame_ok(frame_ok),
        .frame_err(frame_err),
        .preamble_hit(preamble_hit),
        .sfd_hit(sfd_hit),
        .sync_fail(sync_fail)
    );

    ctrl_exec #(
        .PAYLOAD_W(PAYLOAD_W)
    ) u_ctrl_exec (
        .clk(clk_sample),
        .rst_n(rst_n),
        .payload_valid(payload_valid),
        .payload_data(payload_data),
        .led_out(led_out)
    );

    assign crc_ok_dbg       = crc_ok;
    assign frame_ok_dbg     = frame_ok;
    assign frame_err_dbg    = frame_err;
    assign rx_seq_dbg       = seq_data;
    assign rx_payload_dbg   = payload_data;
    assign preamble_hit_dbg = preamble_hit;
    assign sfd_hit_dbg      = sfd_hit;
    assign sync_fail_dbg    = sync_fail;
    // Unified error pulse: any decode/sync/frame failure.
    assign rx_any_err_dbg   = code_err | sync_fail | frame_err;
endmodule
