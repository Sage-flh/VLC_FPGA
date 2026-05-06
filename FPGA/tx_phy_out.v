module tx_phy_out (
    input  wire clk,
    input  wire rst_n,
    input  wire chip_in,
    input  wire chip_valid,
    output reg  led_tx
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            led_tx <= 1'b0;
        end else if (chip_valid) begin
            led_tx <= chip_in;
        end
    end
endmodule

