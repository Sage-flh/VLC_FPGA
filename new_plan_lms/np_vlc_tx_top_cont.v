module np_vlc_tx_top_cont #(
    parameter PREAMBLE16 = 16'hAAAA,
    parameter SFD8       = 8'hD2,
    parameter TYPE8      = 8'h01
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       trigger,
    input  wire [7:0] sw_data,
    output reg        tx_line_bit,
    output reg        tx_line_valid,
    output reg        led_tx,
    output reg        tx_busy,
    output reg        frame_start_dbg,
    output reg        frame_done_dbg,
    output reg [7:0]  seq_dbg,
    output reg [7:0]  payload_dbg
);
    localparam S_IDLE = 2'd0;
    localparam S_SEND = 2'd1;
    localparam S_DONE = 2'd2;

    reg [1:0] state;
    reg [7:0] seq_cnt;
    reg [6:0] bit_idx;
    reg [95:0] code_word;

    wire trig_pulse;
    reg trig_d;
    assign trig_pulse = trigger && !trig_d;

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
            for (i = 7; i >= 0; i = i - 1) c = crc8_step(c, data_in[i]);
            crc8_byte = c;
        end
    endfunction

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

    function [95:0] encode_frame_4b6b;
        input [63:0] frm;
        integer n;
        reg [95:0] outw;
        reg [3:0] nib;
        begin
            outw = 96'd0;
            for (n = 0; n < 16; n = n + 1) begin
                nib = frm[63 - n*4 -: 4];
                outw[95 - n*6 -: 6] = map_4b6b(nib);
            end
            encode_frame_4b6b = outw;
        end
    endfunction

    reg [7:0] crc;
    reg [63:0] frame_info;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            trig_d <= 1'b0;
            state <= S_IDLE;
            seq_cnt <= 8'd0;
            bit_idx <= 7'd0;
            code_word <= 96'd0;
            tx_line_bit <= 1'b0;
            tx_line_valid <= 1'b0;
            led_tx <= 1'b0;
            tx_busy <= 1'b0;
            frame_start_dbg <= 1'b0;
            frame_done_dbg <= 1'b0;
            seq_dbg <= 8'd0;
            payload_dbg <= 8'd0;
        end else begin
            trig_d <= trigger;
            frame_start_dbg <= 1'b0;
            frame_done_dbg <= 1'b0;
            tx_line_valid <= 1'b0;

            case (state)
                S_IDLE: begin
                    tx_busy <= 1'b0;
                    led_tx <= 1'b0;
                    tx_line_bit <= 1'b0;
                    bit_idx <= 7'd0;
                    if (trig_pulse) begin
                        crc = crc8_byte(crc8_byte(crc8_byte(crc8_byte(8'h00, 8'h01), TYPE8), seq_cnt), sw_data);
                        frame_info = {PREAMBLE16, SFD8, 8'h01, TYPE8, seq_cnt, sw_data, crc};
                        code_word <= encode_frame_4b6b(frame_info);
                        seq_dbg <= seq_cnt;
                        payload_dbg <= sw_data;
                        seq_cnt <= seq_cnt + 8'd1;
                        tx_busy <= 1'b1;
                        frame_start_dbg <= 1'b1;
                        state <= S_SEND;
                    end
                end

                S_SEND: begin
                    tx_line_valid <= 1'b1;
                    tx_line_bit <= code_word[95 - bit_idx];
                    led_tx <= code_word[95 - bit_idx];
                    if (bit_idx == 7'd95) begin
                        bit_idx <= 7'd0;
                        state <= S_DONE;
                    end else begin
                        bit_idx <= bit_idx + 7'd1;
                    end
                end

                S_DONE: begin
                    tx_busy <= 1'b0;
                    tx_line_valid <= 1'b0;
                    tx_line_bit <= 1'b0;
                    led_tx <= 1'b0;
                    frame_done_dbg <= 1'b1;
                    state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule

