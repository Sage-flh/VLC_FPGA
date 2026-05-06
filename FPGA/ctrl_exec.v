module ctrl_exec #(
    parameter PAYLOAD_W = 8
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 payload_valid,
    input  wire [PAYLOAD_W-1:0] payload_data,
    output reg  [PAYLOAD_W-1:0] led_out
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            led_out <= {PAYLOAD_W{1'b0}};
        end else if (payload_valid) begin
            led_out <= payload_data;
        end
    end
endmodule

