module rx_frontend_sync #(
    parameter FILTER_LEN = 4
)(
    input  wire clk,
    input  wire rst_n,
    input  wire rx_in_async,  // 来自比较器输出
    output reg  rx_sync       // 同步+去毛刺后的数字信号
);
    reg ff1, ff2;
    reg [$clog2(FILTER_LEN+1)-1:0] stable_cnt;
    reg sample_last;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ff1 <= 1'b0;
            ff2 <= 1'b0;
        end else begin
            ff1 <= rx_in_async;
            ff2 <= ff1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync    <= 1'b0;
            stable_cnt <= {($clog2(FILTER_LEN+1)){1'b0}};
            sample_last<= 1'b0;
        end else begin
            if (ff2 == sample_last) begin
                if (stable_cnt < FILTER_LEN[$clog2(FILTER_LEN+1)-1:0]) begin
                    stable_cnt <= stable_cnt + 1'b1;
                end
            end else begin
                stable_cnt  <= {($clog2(FILTER_LEN+1)){1'b0}};
                sample_last <= ff2;
            end

            if (stable_cnt == FILTER_LEN[$clog2(FILTER_LEN+1)-1:0]) begin
                rx_sync <= sample_last;
            end
        end
    end
endmodule

