module np_oversample_metric #(
    parameter OVERSAMPLE = 8
)(
    input  wire             clk,
    input  wire             rst_n,
    input  wire             sample_in,
    output reg signed [7:0] metric_out,
    output reg              metric_valid
);
    reg [15:0] samp_cnt;
    reg [15:0] one_cnt;
    integer ones_now;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            samp_cnt     <= 16'd0;
            one_cnt      <= 16'd0;
            metric_out   <= 8'sd0;
            metric_valid <= 1'b0;
        end else begin
            metric_valid <= 1'b0;
            if (sample_in) one_cnt <= one_cnt + 16'd1;

            if (samp_cnt == OVERSAMPLE-1) begin
                ones_now = one_cnt + (sample_in ? 16'd1 : 16'd0);
                metric_out <= (ones_now <<< 1) - OVERSAMPLE;
                metric_valid <= 1'b1;
                samp_cnt <= 16'd0;
                one_cnt <= 16'd0;
            end else begin
                samp_cnt <= samp_cnt + 16'd1;
            end
        end
    end
endmodule
