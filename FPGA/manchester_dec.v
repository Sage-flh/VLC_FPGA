module manchester_dec (
    input  wire clk,
    input  wire rst_n,
    input  wire half_bit,
    input  wire half_valid,
    output reg  bit_out,
    output reg  bit_valid,
    output reg  code_err
);
    reg first_half;
    reg first_valid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            first_half  <= 1'b0;
            first_valid <= 1'b0;
            bit_out     <= 1'b0;
            bit_valid   <= 1'b0;
            code_err    <= 1'b0;
        end else begin
            bit_valid <= 1'b0;
            code_err  <= 1'b0;

            if (half_valid) begin
                if (!first_valid) begin
                    first_half  <= half_bit;
                    first_valid <= 1'b1;
                end else begin
                    // 10 -> 1, 01 -> 0, others invalid.
                    if (first_half == 1'b1 && half_bit == 1'b0) begin
                        bit_out     <= 1'b1;
                        bit_valid   <= 1'b1;
                        first_valid <= 1'b0;
                    end else if (first_half == 1'b0 && half_bit == 1'b1) begin
                        bit_out     <= 1'b0;
                        bit_valid   <= 1'b1;
                        first_valid <= 1'b0;
                    end else begin
                        code_err    <= 1'b1;
                        // re-sync using sliding window: keep current half as new first.
                        first_half  <= half_bit;
                        first_valid <= 1'b1;
                    end
                end
            end
        end
    end
endmodule

