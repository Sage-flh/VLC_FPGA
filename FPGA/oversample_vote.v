module oversample_vote #(
    parameter OVERSAMPLE = 8
)(
    input  wire clk,
    input  wire rst_n,
    input  wire sample_in,
    output reg  half_bit,
    output reg  half_valid
);
    localparam CNT_W = $clog2(OVERSAMPLE + 1);

    reg [CNT_W-1:0] sample_cnt;
    reg [CNT_W-1:0] one_cnt;
    wire [CNT_W-1:0] sample_cnt_next = sample_cnt + {{(CNT_W-1){1'b0}}, 1'b1};
    wire [CNT_W-1:0] one_cnt_next = one_cnt + (sample_in ? {{(CNT_W-1){1'b0}}, 1'b1} : {CNT_W{1'b0}});

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample_cnt <= {CNT_W{1'b0}};
            one_cnt    <= {CNT_W{1'b0}};
            half_bit   <= 1'b0;
            half_valid <= 1'b0;
        end else begin
            half_valid <= 1'b0;

            if (sample_cnt_next == OVERSAMPLE) begin
                half_bit   <= (one_cnt_next >= ((OVERSAMPLE+1)/2));
                half_valid <= 1'b1;
                sample_cnt <= {CNT_W{1'b0}};
                one_cnt    <= {CNT_W{1'b0}};
            end else begin
                sample_cnt <= sample_cnt_next;
                one_cnt    <= one_cnt_next;
            end
        end
    end
endmodule
