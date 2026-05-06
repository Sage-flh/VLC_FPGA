module np_vlc_tx_top(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       trigger,
    input  wire [7:0] sw_data,
    output wire       tx_line_bit,
    output wire       tx_line_valid,
    output wire       tx_busy,
    output wire       frame_start_dbg,
    output wire       frame_done_dbg,
    output wire [7:0] seq_dbg,
    output wire [7:0] payload_dbg
);
    wire cmd_valid;
    wire [7:0] cmd_data;
    wire cmd_ready;

    wire info_bit_valid;
    wire info_bit_out;
    wire info_bit_ready;

    np_cmd_gen #(.CMD_W(8)) u_cmd_gen (
        .clk(clk),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .cmd_ready(cmd_ready),
        .cmd_valid(cmd_valid),
        .cmd_data(cmd_data)
    );

    np_frame_builder_tx u_frame_builder_tx (
        .clk(clk),
        .rst_n(rst_n),
        .cmd_valid(cmd_valid),
        .cmd_data(cmd_data),
        .cmd_ready(cmd_ready),
        .bit_ready(info_bit_ready),
        .bit_valid(info_bit_valid),
        .bit_out(info_bit_out),
        .frame_start(frame_start_dbg),
        .frame_done(frame_done_dbg),
        .busy(tx_busy),
        .seq_dbg(seq_dbg),
        .payload_dbg(payload_dbg)
    );

    np_4b6b_enc u_4b6b_enc (
        .clk(clk),
        .rst_n(rst_n),
        .bit_in(info_bit_out),
        .bit_valid(info_bit_valid),
        .bit_ready(info_bit_ready),
        .code_out(tx_line_bit),
        .code_valid(tx_line_valid)
    );
endmodule

