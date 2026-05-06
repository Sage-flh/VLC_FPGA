module np_vlc_rx_top_osr #(
    parameter OVERSAMPLE      = 8,
    parameter FILTER_LEN      = 2,
    parameter PRE_HD_THR      = 1,
    parameter SFD_HD_THR      = 0,
    parameter BYPASS_FRONTEND = 0,
    parameter BYPASS_OVERSAMP = 0,
    parameter EQ_ENABLE       = 1,
    parameter EQ_ADAPT_ENABLE = 1,
    parameter signed EQ_W0_INIT = 64,
    parameter signed EQ_W1_INIT = 0,
    parameter signed EQ_W2_INIT = 0,
    parameter EQ_ADAPT_DECIM = 16,
    parameter USE_EXT_METRIC_EQ = 0
)(
    input  wire       clk_sample,
    input  wire       rst_n,
    input  wire       rx_in_async,
    input  wire signed [7:0] ext_metric_in,
    input  wire              ext_metric_valid,
    input  wire              lms_ref_valid,
    input  wire              lms_ref_bit,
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
    output wire       rx_any_err_dbg,
    output wire signed [7:0]  osr_metric_dbg,
    output wire signed [15:0] eq_metric_dbg,
    output wire               eq_bit_dbg,
    output wire signed [11:0] eq_w0_dbg,
    output wire signed [11:0] eq_w1_dbg,
    output wire signed [11:0] eq_w2_dbg
);
    wire rx_sync;
    wire osr_bit;
    wire osr_valid;
    wire signed [7:0] osr_metric;
    wire osr_metric_valid;
    wire signed [7:0] eq_in_metric;
    wire eq_in_valid;
    wire signed [15:0] eq_metric;
    wire eq_metric_valid;
    wire signed [11:0] eq_w0, eq_w1, eq_w2;
    wire rx_code_bit;
    wire rx_code_valid;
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

    assign eq_in_metric = (USE_EXT_METRIC_EQ != 0) ? ext_metric_in : osr_metric;
    assign eq_in_valid  = (USE_EXT_METRIC_EQ != 0) ? ext_metric_valid : osr_metric_valid;

    generate
        if (BYPASS_OVERSAMP) begin : g_bypass_os
            assign osr_bit = rx_sync;
            assign osr_valid = 1'b1;
            assign osr_metric = rx_sync ? 8'sd1 : -8'sd1;
            assign osr_metric_valid = 1'b1;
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

            np_oversample_metric #(
                .OVERSAMPLE(OVERSAMPLE)
            ) u_oversample_metric (
                .clk(clk_sample),
                .rst_n(rst_n),
                .sample_in(rx_sync),
                .metric_out(osr_metric),
                .metric_valid(osr_metric_valid)
            );
        end
    endgenerate

    generate
        if (EQ_ENABLE) begin : g_use_lms
            np_eq_lms3 #(
                .W0_INIT(EQ_W0_INIT),
                .W1_INIT(EQ_W1_INIT),
                .W2_INIT(EQ_W2_INIT),
                .SCALE_SHIFT(6),
                .ADAPT_ENABLE(EQ_ADAPT_ENABLE),
                .ADAPT_DECIM(EQ_ADAPT_DECIM)
            ) u_eq_lms3 (
                .clk(clk_sample),
                .rst_n(rst_n),
                .x_in(eq_in_metric),
                .x_valid(eq_in_valid),
                .ref_sym_valid(lms_ref_valid),
                .ref_sym(lms_ref_bit),
                .y_out(eq_metric),
                .y_valid(eq_metric_valid),
                .w0_dbg(eq_w0),
                .w1_dbg(eq_w1),
                .w2_dbg(eq_w2)
            );

            assign rx_code_bit = (eq_metric >= 0);
            assign rx_code_valid = eq_metric_valid;
        end else begin : g_bypass_lms
            assign eq_metric = {{8{eq_in_metric[7]}}, eq_in_metric};
            assign eq_metric_valid = eq_in_valid;
            assign eq_w0 = 12'sd64;
            assign eq_w1 = 12'sd0;
            assign eq_w2 = 12'sd0;
            // Fair non-equalized baseline: same soft-metric slicer path,
            // but without adaptive/FFE equalization.
            assign rx_code_bit = (eq_metric >= 0);
            assign rx_code_valid = eq_metric_valid;
        end
    endgenerate

    np_6b4b_dec u_6b4b_dec (
        .clk(clk_sample),
        .rst_n(rst_n),
        .code_in(rx_code_bit),
        .code_valid(rx_code_valid),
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
    assign osr_metric_dbg = osr_metric;
    assign eq_metric_dbg = eq_metric;
    assign eq_bit_dbg = rx_code_bit;
    assign eq_w0_dbg = eq_w0;
    assign eq_w1_dbg = eq_w1;
    assign eq_w2_dbg = eq_w2;
endmodule
