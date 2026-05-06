module np_vlc_rx_top(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx_line_bit,
    input  wire       rx_line_valid,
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
    wire info_bit;
    wire info_valid;
    wire dec_err;

    wire payload_valid;
    wire [7:0] payload_data;
    wire [7:0] seq_data;
    wire crc_ok;
    wire frame_ok;
    wire frame_err;
    wire preamble_hit;
    wire sfd_hit;
    wire sync_fail;

    np_6b4b_dec u_6b4b_dec (
        .clk(clk),
        .rst_n(rst_n),
        .code_in(rx_line_bit),
        .code_valid(rx_line_valid),
        .bit_out(info_bit),
        .bit_valid(info_valid),
        .code_err(dec_err)
    );

    np_frame_parser_rx u_frame_parser_rx (
        .clk(clk),
        .rst_n(rst_n),
        .bit_in(info_bit),
        .bit_valid(info_valid),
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

    always @(posedge clk or negedge rst_n) begin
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
