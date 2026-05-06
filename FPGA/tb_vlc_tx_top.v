`timescale 1ns/1ps

module tb_vlc_tx_top;
    reg       clk;
    reg       rst_n;
    reg       trigger;
    reg [7:0] sw_data;
    wire      led_tx;
    wire      tx_busy;
    wire      frame_start_dbg;
    wire      frame_done_dbg;
    wire [7:0] tx_seq_dbg;
    wire [7:0] tx_payload_dbg;

    vlc_tx_top #(
        .CMD_W(8),
        .PREAMBLE16(16'hAAAA),
        .SFD8(8'hD2),
        .TYPE8(8'h01)
    ) dut (
        .clk(clk),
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

    wire bit_valid = dut.u_frame_builder_tx.bit_valid;
    wire bit_out   = dut.u_frame_builder_tx.bit_out;
    wire bit_ready = dut.u_manchester_enc.bit_ready;
    wire chip_valid= dut.u_manchester_enc.chip_valid;
    wire chip_out  = dut.u_manchester_enc.chip_out;

    always #5 clk = ~clk;

    integer bit_cnt, chip_cnt;
    reg [63:0] bit_vec;
    reg [127:0] chip_vec;
    integer i;
    reg mismatch;

    always @(posedge clk) begin
        if (!rst_n) begin
            bit_cnt  <= 0;
            chip_cnt <= 0;
            bit_vec  <= 64'd0;
            chip_vec <= 128'd0;
            mismatch <= 1'b0;
        end else begin
            if (bit_valid && bit_ready) begin
                if (bit_cnt < 64) bit_vec[63-bit_cnt] <= bit_out;
                bit_cnt <= bit_cnt + 1;
            end
            if (chip_valid) begin
                if (chip_cnt < 128) chip_vec[127-chip_cnt] <= chip_out;
                chip_cnt <= chip_cnt + 1;
            end
        end
    end

    initial begin
        $dumpfile("fpga_tx.vcd");
        $dumpvars(0, tb_vlc_tx_top);

        clk = 0; rst_n = 0; trigger = 0; sw_data = 8'hA5;
        #60 rst_n = 1;
        #40 trigger = 1;
        #10 trigger = 0;

        wait (frame_start_dbg);
        wait (frame_done_dbg);
        repeat(4) @(posedge clk);

        $display("[TX] seq=%0d payload=0x%02h bit_cnt=%0d chip_cnt=%0d", tx_seq_dbg, tx_payload_dbg, bit_cnt, chip_cnt);

        if (bit_cnt != 64) begin
            $display("[TX][FAIL] expected 64 info bits");
        end else if (chip_cnt != 128) begin
            $display("[TX][FAIL] expected 128 Manchester chips");
        end else begin
            mismatch = 1'b0;
            for (i = 0; i < 64; i = i + 1) begin
                if (chip_vec[127-(2*i)] !== bit_vec[63-i]) begin
                    $display("[TX][FAIL] chip pair first mismatch at bit %0d", i);
                    mismatch = 1'b1;
                end
                if (chip_vec[127-(2*i+1)] !== ~bit_vec[63-i]) begin
                    $display("[TX][FAIL] chip pair second mismatch at bit %0d", i);
                    mismatch = 1'b1;
                end
            end
            if (!mismatch) $display("[TX][PASS]");
        end
        #20 $finish;
    end
endmodule
