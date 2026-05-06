module np_rx_frontend_sync #(
    parameter FILTER_LEN = 2
)(
    input  wire clk,
    input  wire rst_n,
    input  wire rx_in_async,
    output reg  rx_sync
);
    reg ff1, ff2;
    reg [7:0] stable_cnt;
    reg cand;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ff1 <= 1'b0;
            ff2 <= 1'b0;
            rx_sync <= 1'b0;
            stable_cnt <= 8'd0;
            cand <= 1'b0;
        end else begin
            // 2FF synchronizer
            ff1 <= rx_in_async;
            ff2 <= ff1;

            if (FILTER_LEN <= 1) begin
                rx_sync <= ff2;
            end else begin
                if (ff2 == rx_sync) begin
                    stable_cnt <= 8'd0;
                    cand <= ff2;
                end else begin
                    if (ff2 != cand) begin
                        cand <= ff2;
                        stable_cnt <= 8'd1;
                    end else begin
                        if (stable_cnt >= (FILTER_LEN-1)) begin
                            rx_sync <= cand;
                            stable_cnt <= 8'd0;
                        end else begin
                            stable_cnt <= stable_cnt + 8'd1;
                        end
                    end
                end
            end
        end
    end
endmodule

