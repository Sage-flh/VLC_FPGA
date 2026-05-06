module np_tx_ook_phy(
    input  wire clk,
    input  wire rst_n,
    input  wire code_bit,
    input  wire code_valid,
    output reg  led_tx
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            led_tx <= 1'b0;
        end else begin
            // OOK: valid symbol uses bit value, idle keeps LED off.
            led_tx <= code_valid ? code_bit : 1'b0;
        end
    end
endmodule

