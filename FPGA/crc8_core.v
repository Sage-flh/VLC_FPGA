module crc8_core (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       init,      // 拉高1拍清零CRC
    input  wire       en,        // 拉高时输入1bit参与计算
    input  wire       bit_in,    // 串行输入bit（MSB-first）
    output reg [7:0]  crc_out
);
    localparam [7:0] POLY = 8'h07;

    wire feedback = crc_out[7] ^ bit_in;
    wire [7:0] crc_shift = {crc_out[6:0], 1'b0};
    wire [7:0] crc_next  = feedback ? (crc_shift ^ POLY) : crc_shift;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            crc_out <= 8'h00;
        end else if (init) begin
            crc_out <= 8'h00;
        end else if (en) begin
            crc_out <= crc_next;
        end
    end
endmodule

