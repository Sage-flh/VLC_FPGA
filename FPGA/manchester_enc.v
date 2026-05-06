module manchester_enc (
    input  wire clk,
    input  wire rst_n,
    input  wire bit_in,
    input  wire bit_valid,
    output wire bit_ready,
    output reg  chip_out,
    output reg  chip_valid
);
    reg second_pending;
    reg second_chip;

    assign bit_ready = ~second_pending;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            second_pending <= 1'b0;
            second_chip    <= 1'b0;
            chip_out       <= 1'b0;
            chip_valid     <= 1'b0;
        end else begin
            chip_valid <= 1'b0;

            if (second_pending) begin
                chip_out       <= second_chip;
                chip_valid     <= 1'b1;
                second_pending <= 1'b0;
            end else if (bit_valid) begin
                // Manchester: 1 -> 10, 0 -> 01
                chip_out       <= bit_in ? 1'b1 : 1'b0;
                chip_valid     <= 1'b1;
                second_chip    <= bit_in ? 1'b0 : 1'b1;
                second_pending <= 1'b1;
            end
        end
    end
endmodule

