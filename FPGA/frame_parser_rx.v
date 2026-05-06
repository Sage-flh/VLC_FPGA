module frame_parser_rx #(
    parameter PAYLOAD_W  = 8,
    parameter PREAMBLE16 = 16'hAAAA,
    parameter SFD8       = 8'hD2,
    parameter TYPE8      = 8'h01,
    parameter PRE_HD_THR = 1,
    parameter SFD_HD_THR = 0
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 bit_in,
    input  wire                 bit_valid,
    input  wire                 code_err,
    output reg                  payload_valid,
    output reg  [PAYLOAD_W-1:0] payload_data,
    output reg  [7:0]           seq_data,
    output reg                  crc_ok,
    output reg                  frame_ok,
    output reg                  frame_err,
    output reg                  preamble_hit,
    output reg                  sfd_hit,
    output reg                  sync_fail
);
    localparam S_SEARCH  = 1'b0;
    localparam S_COLLECT = 1'b1;

    localparam LEN8 = PAYLOAD_W / 8;
    localparam REST_W = 8 + 8 + 8 + PAYLOAD_W + 8; // LEN + TYPE + SEQ + PAYLOAD + CRC

    reg state;
    reg [23:0] sync_shift;
    reg [REST_W-1:0] data_shift;
    reg [7:0] data_cnt;

    reg [23:0] sync_word;
    reg [15:0] pre_word;
    reg [7:0]  sfd_word;

    reg [7:0] len_b, type_b, seq_b, crc_b;
    reg [PAYLOAD_W-1:0] pay_b;
    reg [7:0] crc_calc;
    reg [REST_W-1:0] data_all;

    integer hd_pre;
    integer hd_sfd;

    function [7:0] crc8_step;
        input [7:0] crc_in;
        input       bit_d;
        reg         fb;
        reg [7:0]   shift;
        begin
            fb = crc_in[7] ^ bit_d;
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

    function integer hd16;
        input [15:0] a;
        input [15:0] b;
        integer k;
        begin
            hd16 = 0;
            for (k = 0; k < 16; k = k + 1) begin
                if (a[k] ^ b[k]) hd16 = hd16 + 1;
            end
        end
    endfunction

    function integer hd8;
        input [7:0] a;
        input [7:0] b;
        integer k;
        begin
            hd8 = 0;
            for (k = 0; k < 8; k = k + 1) begin
                if (a[k] ^ b[k]) hd8 = hd8 + 1;
            end
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= S_SEARCH;
            sync_shift    <= 24'd0;
            data_shift    <= {REST_W{1'b0}};
            data_cnt      <= 8'd0;
            payload_valid <= 1'b0;
            payload_data  <= {PAYLOAD_W{1'b0}};
            seq_data      <= 8'd0;
            crc_ok        <= 1'b0;
            frame_ok      <= 1'b0;
            frame_err     <= 1'b0;
            preamble_hit  <= 1'b0;
            sfd_hit       <= 1'b0;
            sync_fail     <= 1'b0;
        end else begin
            payload_valid <= 1'b0;
            frame_ok      <= 1'b0;
            frame_err     <= 1'b0;
            crc_ok        <= 1'b0;
            preamble_hit  <= 1'b0;
            sfd_hit       <= 1'b0;
            sync_fail     <= 1'b0;

            if (code_err) begin
                state <= S_SEARCH;
                data_cnt <= 8'd0;
                sync_fail <= 1'b1;
            end else if (bit_valid) begin
                case (state)
                    S_SEARCH: begin
                        sync_word = {sync_shift[22:0], bit_in};
                        pre_word = sync_word[23:8];
                        sfd_word = sync_word[7:0];
                        hd_pre = hd16(pre_word, PREAMBLE16);
                        hd_sfd = hd8(sfd_word, SFD8);
                        sync_shift <= sync_word;

                        if (hd_pre <= PRE_HD_THR) begin
                            preamble_hit <= 1'b1;
                            if (hd_sfd <= SFD_HD_THR) begin
                                sfd_hit <= 1'b1;
                                state <= S_COLLECT;
                                data_cnt <= 8'd0;
                                data_shift <= {REST_W{1'b0}};
                            end else begin
                                sync_fail <= 1'b1;
                            end
                        end
                    end

                    S_COLLECT: begin
                        data_shift <= {data_shift[REST_W-2:0], bit_in};
                        if (data_cnt == REST_W-1) begin
                            data_all = {data_shift[REST_W-2:0], bit_in};
                            len_b  = data_all[REST_W-1 -: 8];
                            type_b = data_all[REST_W-9 -: 8];
                            seq_b  = data_all[REST_W-17 -: 8];
                            pay_b  = data_all[REST_W-25 -: PAYLOAD_W];
                            crc_b  = data_all[7:0];

                            crc_calc = crc8_byte(crc8_byte(crc8_byte(crc8_byte(8'h00, len_b), type_b), seq_b), pay_b[7:0]);
                            if ((len_b == LEN8[7:0]) && (type_b == TYPE8) && (crc_calc == crc_b)) begin
                                payload_valid <= 1'b1;
                                payload_data  <= pay_b;
                                seq_data      <= seq_b;
                                crc_ok        <= 1'b1;
                                frame_ok      <= 1'b1;
                            end else begin
                                frame_err <= 1'b1;
                            end
                            state <= S_SEARCH;
                            data_cnt <= 8'd0;
                        end else begin
                            data_cnt <= data_cnt + 8'd1;
                        end
                    end

                    default: state <= S_SEARCH;
                endcase
            end
        end
    end
endmodule
