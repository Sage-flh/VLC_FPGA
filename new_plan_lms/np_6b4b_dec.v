module np_6b4b_dec(
    input  wire clk,
    input  wire rst_n,
    input  wire code_in,
    input  wire code_valid,
    output reg  bit_out,
    output reg  bit_valid,
    output reg  code_err
);
    localparam S_COLLECT = 1'b0;
    localparam S_OUTPUT  = 1'b1;

    reg state;
    reg [2:0] code_cnt;
    reg [5:0] codeword;
    reg [1:0] out_cnt;
    reg [3:0] nibble;
    reg       nib_ok;
    reg       aligned;
    reg [2:0] fill_cnt;

    function [3:0] map_6b4b;
        input [5:0] c;
        begin
            case (c)
                6'b000111: map_6b4b = 4'h0;
                6'b001011: map_6b4b = 4'h1;
                6'b001101: map_6b4b = 4'h2;
                6'b001110: map_6b4b = 4'h3;
                6'b010011: map_6b4b = 4'h4;
                6'b010101: map_6b4b = 4'h5;
                6'b010110: map_6b4b = 4'h6;
                6'b011001: map_6b4b = 4'h7;
                6'b011010: map_6b4b = 4'h8;
                6'b011100: map_6b4b = 4'h9;
                6'b100011: map_6b4b = 4'hA;
                6'b100101: map_6b4b = 4'hB;
                6'b100110: map_6b4b = 4'hC;
                6'b101001: map_6b4b = 4'hD;
                6'b101010: map_6b4b = 4'hE;
                6'b101100: map_6b4b = 4'hF;
                default:   map_6b4b = 4'h0;
            endcase
        end
    endfunction

    function is_valid_code;
        input [5:0] c;
        begin
            case (c)
                6'b000111, 6'b001011, 6'b001101, 6'b001110,
                6'b010011, 6'b010101, 6'b010110, 6'b011001,
                6'b011010, 6'b011100, 6'b100011, 6'b100101,
                6'b100110, 6'b101001, 6'b101010, 6'b101100: is_valid_code = 1'b1;
                default: is_valid_code = 1'b0;
            endcase
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_COLLECT;
            code_cnt  <= 3'd0;
            codeword  <= 6'd0;
            out_cnt   <= 2'd0;
            nibble    <= 4'd0;
            nib_ok    <= 1'b0;
            aligned   <= 1'b0;
            fill_cnt  <= 3'd0;
            bit_out   <= 1'b0;
            bit_valid <= 1'b0;
            code_err  <= 1'b0;
        end else begin
            bit_valid <= 1'b0;
            code_err  <= 1'b0;
            case (state)
                S_COLLECT: begin
                    if (code_valid) begin
                        codeword <= {codeword[4:0], code_in};
                        if (!aligned) begin
                            if (fill_cnt < 3'd5) fill_cnt <= fill_cnt + 3'd1;
                            if (fill_cnt >= 3'd5) begin
                                if (is_valid_code({codeword[4:0], code_in})) begin
                                    aligned <= 1'b1;
                                    nibble <= map_6b4b({codeword[4:0], code_in});
                                    nib_ok <= 1'b1;
                                    out_cnt <= 2'd0;
                                    code_cnt <= 3'd0;
                                    state <= S_OUTPUT;
                                end
                            end
                        end else begin
                            if (code_cnt == 3'd5) begin
                                nibble <= map_6b4b({codeword[4:0], code_in});
                                nib_ok <= is_valid_code({codeword[4:0], code_in});
                                out_cnt <= 2'd0;
                                code_cnt <= 3'd0;
                                state <= S_OUTPUT;
                            end else begin
                                code_cnt <= code_cnt + 3'd1;
                            end
                        end
                    end
                end

                S_OUTPUT: begin
                    bit_valid <= 1'b1;
                    bit_out <= nibble[3 - out_cnt];
                    if (!nib_ok && out_cnt == 2'd0) begin
                        code_err <= 1'b1;
                        aligned <= 1'b0;
                        fill_cnt <= 3'd0;
                    end
                    if (out_cnt == 2'd3) begin
                        out_cnt <= 2'd0;
                        state <= S_COLLECT;
                    end else begin
                        out_cnt <= out_cnt + 2'd1;
                    end
                end

                default: state <= S_COLLECT;
            endcase
        end
    end
endmodule
