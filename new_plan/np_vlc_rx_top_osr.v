module np_vlc_rx_top_osr #(
    parameter OVERSAMPLE      = 8,
    parameter FILTER_LEN      = 2,
    parameter PRE_HD_THR      = 1,
    parameter SFD_HD_THR      = 0,
    parameter BYPASS_FRONTEND = 0,
    parameter BYPASS_OVERSAMP = 0
)(
    input  wire       clk_sample,
    input  wire       rst_n,
    input  wire       rx_in_async,
    output reg  [7:0] led_out,
    output wire       frame_ok_dbg,
    output wire       frame_err_dbg,
    output wire       crc_ok_dbg,
    output wire [7:0] seq_dbg,
    output wire [7:0] payload_dbg,
    output wire       dec_code_err_dbg,
    output wire       preamble_hit_dbg,
    output wire       sfd_hit_dbg,
    output wire       sync_fail_dbg,
    output wire       rx_any_err_dbg
);
    wire rx_sync;
    wire osr_bit;
    wire osr_valid;
    wire dec_bit;
    wire dec_valid;
    wire dec_err;
    wire payload_valid;
    wire [7:0] payload_data;
    wire [7:0] seq_data;
    wire crc_ok;
    wire frame_ok;
    wire frame_err;
    wire preamble_hit, sfd_hit, sync_fail;

    generate
        if (BYPASS_FRONTEND) begin : g_bypass_fe
            assign rx_sync = rx_in_async;
        end else begin : g_use_fe
            np_rx_frontend_sync #(
                .FILTER_LEN(FILTER_LEN)
            ) u_rx_frontend_sync (
                .clk(clk_sample),
                .rst_n(rst_n),
                .rx_in_async(rx_in_async),
                .rx_sync(rx_sync)
            );
        end
    endgenerate

    generate
        if (BYPASS_OVERSAMP) begin : g_bypass_os
            assign osr_bit = rx_sync;
            assign osr_valid = 1'b1;
        end else begin : g_use_os
            np_oversample_vote #(
                .OVERSAMPLE(OVERSAMPLE)
            ) u_oversample_vote (
                .clk(clk_sample),
                .rst_n(rst_n),
                .sample_in(rx_sync),
                .bit_out(osr_bit),
                .bit_valid(osr_valid)
            );
        end
    endgenerate

    np_6b4b_dec u_6b4b_dec (
        .clk(clk_sample),
        .rst_n(rst_n),
        .code_in(osr_bit),
        .code_valid(osr_valid),
        .bit_out(dec_bit),
        .bit_valid(dec_valid),
        .code_err(dec_err)
    );

    np_frame_parser_rx #(
        .PRE_HD_THR(PRE_HD_THR),
        .SFD_HD_THR(SFD_HD_THR)
    ) u_frame_parser_rx (
        .clk(clk_sample),
        .rst_n(rst_n),
        .bit_in(dec_bit),
        .bit_valid(dec_valid),
        .code_err(dec_err),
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

    always @(posedge clk_sample or negedge rst_n) begin
        if (!rst_n) begin
            led_out <= 8'h00;
        end else if (payload_valid) begin
            led_out <= payload_data;
        end
    end

    assign frame_ok_dbg = frame_ok;
    assign frame_err_dbg = frame_err;
    assign crc_ok_dbg = crc_ok;
    assign seq_dbg = seq_data;
    assign payload_dbg = payload_data;
    assign dec_code_err_dbg = dec_err;
    assign preamble_hit_dbg = preamble_hit;
    assign sfd_hit_dbg = sfd_hit;
    assign sync_fail_dbg = sync_fail;
    assign rx_any_err_dbg = dec_err | sync_fail | frame_err;
endmodule
