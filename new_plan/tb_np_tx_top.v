`timescale 1ns/1ps

module tb_np_tx_top;
    reg clk;
    reg rst_n;
    reg trigger;
    reg [7:0] sw_data;

    wire tx_line_bit;
    wire tx_line_valid;
    wire tx_busy;
    wire frame_start_dbg;
    wire frame_done_dbg;
    wire [7:0] seq_dbg;
    wire [7:0] payload_dbg;

    np_vlc_tx_top dut (
        .clk(clk),
        .rst_n(rst_n),
        .trigger(trigger),
        .sw_data(sw_data),
        .tx_line_bit(tx_line_bit),
        .tx_line_valid(tx_line_valid),
        .tx_busy(tx_busy),
        .frame_start_dbg(frame_start_dbg),
        .frame_done_dbg(frame_done_dbg),
        .seq_dbg(seq_dbg),
        .payload_dbg(payload_dbg)
    );

    always #5 clk = ~clk;

    integer code_cnt;
    reg [255:0] code_shift;

    always @(posedge clk) begin
        if (!rst_n) begin
            code_cnt <= 0;
            code_shift <= 256'd0;
        end else begin
            if (tx_line_valid) begin
                code_shift <= {code_shift[254:0], tx_line_bit};
                code_cnt <= code_cnt + 1;
            end
        end
    end

    initial begin
        $dumpfile("np_tx.vcd");
        $dumpvars(0, tb_np_tx_top);

        clk = 1'b0;
        rst_n = 1'b0;
        trigger = 1'b0;
        sw_data = 8'hA5;

        #40;
        rst_n = 1'b1;
        #30;
        trigger = 1'b1;
        #10;
        trigger = 1'b0;

        wait (frame_start_dbg);
        wait (frame_done_dbg);
        repeat(10) @(posedge clk);

        $display("[NP_TX] seq=%0d payload=0x%02h code_cnt=%0d (expect 96)", seq_dbg, payload_dbg, code_cnt);
        if (code_cnt == 96) begin
            $display("[NP_TX][PASS]");
        end else begin
            $display("[NP_TX][FAIL]");
        end

        #20;
        $finish;
    end
endmodule

