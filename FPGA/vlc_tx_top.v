module vlc_tx_top #(
    parameter CMD_W      = 8,
    parameter PREAMBLE16 = 16'hAAAA,
    parameter SFD8       = 8'hD2,
    parameter TYPE8      = 8'h01
)(
    input  wire             clk,
    input  wire             rst_n,
    input  wire             trigger,
    input  wire [CMD_W-1:0] sw_data,
    output wire             led_tx,
    output wire             tx_busy,
    output wire             frame_start_dbg,
    output wire             frame_done_dbg,
    output wire [7:0]       tx_seq_dbg,
    output wire [CMD_W-1:0] tx_payload_dbg
);
    wire             cmd_valid;
    wire [CMD_W-1:0] cmd_data;
    wire             cmd_ready;
    wire             bit_valid, bit_out, bit_ready;
    wire             chip_out, chip_valid;

    cmd_gen #(
        .CMD_W(CMD_W)
    ) u_cmd_gen (
        .clk(clk),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .cmd_ready(cmd_ready),
        .cmd_valid(cmd_valid),
        .cmd_data(cmd_data)
    );

    frame_builder_tx #(
        .PAYLOAD_W(CMD_W),
        .PREAMBLE16(PREAMBLE16),
        .SFD8(SFD8),
        .TYPE8(TYPE8)
    ) u_frame_builder_tx (
        .clk(clk),
        .rst_n(rst_n),
        .cmd_valid(cmd_valid),
        .cmd_data(cmd_data),
        .cmd_ready(cmd_ready),
        .bit_ready(bit_ready),
        .frame_start(frame_start_dbg),
        .frame_done(frame_done_dbg),
        .bit_valid(bit_valid),
        .bit_out(bit_out),
        .busy(tx_busy),
        .seq_dbg(tx_seq_dbg),
        .payload_dbg(tx_payload_dbg)
    );

    manchester_enc u_manchester_enc (
        .clk(clk),
        .rst_n(rst_n),
        .bit_in(bit_out),
        .bit_valid(bit_valid),
        .bit_ready(bit_ready),
        .chip_out(chip_out),
        .chip_valid(chip_valid)
    );

    tx_phy_out u_tx_phy_out (
        .clk(clk),
        .rst_n(rst_n),
        .chip_in(chip_out),
        .chip_valid(chip_valid),
        .led_tx(led_tx)
    );
endmodule

