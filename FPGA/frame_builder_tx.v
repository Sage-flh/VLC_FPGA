module frame_builder_tx #(
    parameter PAYLOAD_W  = 8,
    parameter PREAMBLE16 = 16'hAAAA,
    parameter SFD8       = 8'hD2,
    parameter TYPE8      = 8'h01
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 cmd_valid,
    input  wire [PAYLOAD_W-1:0] cmd_data,
    output wire                 cmd_ready,
    input  wire                 bit_ready,
    output wire                 bit_valid,
    output wire                 bit_out,
    output reg                  frame_start,
    output reg                  frame_done,
    output reg                  busy,
    output reg  [7:0]           seq_dbg,
    output reg  [PAYLOAD_W-1:0] payload_dbg
);
    localparam S_IDLE = 2'd0;
    localparam S_SEND = 2'd1;
    localparam S_DONE = 2'd2;

    localparam LEN8 = PAYLOAD_W / 8;
    localparam FRAME_W = 16 + 8 + 8 + 8 + 8 + PAYLOAD_W + 8;

    reg [1:0] state;
    reg [7:0] seq_cnt;
    reg [7:0] bit_idx;
    reg [FRAME_W-1:0] frame_word;

    assign cmd_ready = (state == S_IDLE);
    assign bit_valid = (state == S_SEND);
    assign bit_out   = frame_word[FRAME_W-1-bit_idx];

    wire fire = bit_valid && bit_ready;

    function [7:0] crc8_step;
        input [7:0] crc_in;
        input       bit_in;
        reg         fb;
        reg [7:0]   shift;
        begin
            fb = crc_in[7] ^ bit_in;
            shift = {crc_in[6:0], 1'b0};
            crc8_step = fb ? (shift ^ 8'h07) : shift;
        end
    endfunction

    function [7:0] crc8_byte;
        input [7:0] crc_in;
        input [7:0] data_in;
        integer i;
        reg [7:0] c;
        begin
            c = crc_in;
            for (i = 7; i >= 0; i = i - 1) begin
                c = crc8_step(c, data_in[i]);
            end
            crc8_byte = c;
        end
    endfunction

    reg [7:0] crc8;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= S_IDLE;
            seq_cnt     <= 8'd0;
            bit_idx     <= 8'd0;
            frame_word  <= {FRAME_W{1'b0}};
            frame_start <= 1'b0;
            frame_done  <= 1'b0;
            busy        <= 1'b0;
            seq_dbg     <= 8'd0;
            payload_dbg <= {PAYLOAD_W{1'b0}};
        end else begin
            frame_start <= 1'b0;
            frame_done  <= 1'b0;

            case (state)
                S_IDLE: begin
                    busy <= 1'b0;
                    bit_idx <= 8'd0;
                    if (cmd_valid) begin
                        crc8 = crc8_byte(crc8_byte(crc8_byte(crc8_byte(8'h00, LEN8[7:0]), TYPE8), seq_cnt), cmd_data[7:0]);
                        frame_word <= {PREAMBLE16, SFD8, LEN8[7:0], TYPE8, seq_cnt, cmd_data, crc8};
                        seq_dbg <= seq_cnt;
                        payload_dbg <= cmd_data;
                        seq_cnt <= seq_cnt + 8'd1;
                        busy <= 1'b1;
                        frame_start <= 1'b1;
                        state <= S_SEND;
                    end
                end

                S_SEND: begin
                    if (fire) begin
                        if (bit_idx == FRAME_W-1) begin
                            bit_idx <= 8'd0;
                            state <= S_DONE;
                        end else begin
                            bit_idx <= bit_idx + 8'd1;
                        end
                    end
                end

                S_DONE: begin
                    busy <= 1'b0;
                    frame_done <= 1'b1;
                    state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule

