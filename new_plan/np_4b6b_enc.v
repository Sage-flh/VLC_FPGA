module np_4b6b_enc(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       bit_in,
    input  wire       bit_valid,
    output wire       bit_ready,
    output reg        code_out,
    output reg        code_valid
);
    localparam S_COLLECT = 1'b0;
    localparam S_OUTPUT  = 1'b1;

    reg state;
    reg [1:0] nib_cnt;
    reg [3:0] nibble;
    reg [2:0] out_idx;
    reg [5:0] codeword;

    assign bit_ready = (state == S_COLLECT);
    wire fire = bit_valid && bit_ready;

    function [5:0] map_4b6b;
        input [3:0] d;
        begin
            case (d)
                4'h0: map_4b6b = 6'b000111;
                4'h1: map_4b6b = 6'b001011;
                4'h2: map_4b6b = 6'b001101;
                4'h3: map_4b6b = 6'b001110;
                4'h4: map_4b6b = 6'b010011;
                4'h5: map_4b6b = 6'b010101;
                4'h6: map_4b6b = 6'b010110;
                4'h7: map_4b6b = 6'b011001;
                4'h8: map_4b6b = 6'b011010;
                4'h9: map_4b6b = 6'b011100;
                4'hA: map_4b6b = 6'b100011;
                4'hB: map_4b6b = 6'b100101;
                4'hC: map_4b6b = 6'b100110;
                4'hD: map_4b6b = 6'b101001;
                4'hE: map_4b6b = 6'b101010;
                default: map_4b6b = 6'b101100;
            endcase
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_COLLECT;
            nib_cnt    <= 2'd0;
            nibble     <= 4'd0;
            out_idx    <= 3'd0;
            codeword   <= 6'd0;
            code_out   <= 1'b0;
            code_valid <= 1'b0;
        end else begin
            code_valid <= 1'b0;

            case (state)
                S_COLLECT: begin
                    if (fire) begin
                        nibble <= {nibble[2:0], bit_in};
                        if (nib_cnt == 2'd3) begin
                            codeword <= map_4b6b({nibble[2:0], bit_in});
                            out_idx <= 3'd0;
                            state <= S_OUTPUT;
                        end
                        nib_cnt <= nib_cnt + 2'd1;
                    end
                end

                S_OUTPUT: begin
                    code_valid <= 1'b1;
                    code_out <= codeword[5 - out_idx];
                    if (out_idx == 3'd5) begin
                        out_idx <= 3'd0;
                        state <= S_COLLECT;
                    end else begin
                        out_idx <= out_idx + 3'd1;
                    end
                end

                default: state <= S_COLLECT;
            endcase
        end
    end
endmodule

