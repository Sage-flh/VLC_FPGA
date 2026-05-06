module np_eq_lms3 #(
    parameter signed W0_INIT = 64,   // Q6
    parameter signed W1_INIT = 0,
    parameter signed W2_INIT = 0,
    parameter SCALE_SHIFT    = 6,
    parameter ADAPT_ENABLE   = 1,
    parameter ADAPT_DECIM    = 16,
    parameter MAX_UPDATES    = 4096,
    parameter MU_NUM         = 1,
    parameter DEN_EPS        = 1024,
    parameter MAX_STEP       = 1,
    parameter GUARD_ENABLE   = 1,
    parameter GUARD_THR      = 16
)(
    input  wire              clk,
    input  wire              rst_n,
    input  wire signed [7:0] x_in,
    input  wire              x_valid,
    input  wire              ref_sym_valid,
    input  wire              ref_sym,
    output reg signed [15:0] y_out,
    output reg               y_valid,
    output reg signed [11:0] w0_dbg,
    output reg signed [11:0] w1_dbg,
    output reg signed [11:0] w2_dbg
);
    reg signed [7:0] x0, x1, x2;
    reg signed [23:0] acc;
    reg signed [15:0] y_now;
    reg signed [15:0] raw_now;
    reg signed [15:0] d_now;
    reg signed [15:0] e_now;
    reg [15:0] x0_sq, x1_sq, x2_sq;
    reg [17:0] den_now;
    reg signed [31:0] n0, n1, n2;
    reg signed [15:0] step0, step1, step2;
    reg [15:0] adapt_cnt;
    reg [15:0] upd_cnt;

    function signed [11:0] clip12;
        input signed [15:0] v;
        begin
            if (v > 16'sd2047) clip12 = 12'sd2047;
            else if (v < -16'sd2048) clip12 = -12'sd2048;
            else clip12 = v[11:0];
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x0 <= 8'sd0;
            x1 <= 8'sd0;
            x2 <= 8'sd0;
            y_out <= 16'sd0;
            y_valid <= 1'b0;
            w0_dbg <= W0_INIT[11:0];
            w1_dbg <= W1_INIT[11:0];
            w2_dbg <= W2_INIT[11:0];
            adapt_cnt <= 16'd0;
            upd_cnt <= 16'd0;
        end else begin
            y_valid <= 1'b0;
            if (x_valid) begin
                x2 <= x1;
                x1 <= x0;
                x0 <= x_in;

                acc = w0_dbg * x_in + w1_dbg * x0 + w2_dbg * x1;
                y_now = acc >>> SCALE_SHIFT;
                raw_now = {{8{x_in[7]}}, x_in};
                if (GUARD_ENABLE &&
                    (raw_now >= GUARD_THR || raw_now <= -GUARD_THR) &&
                    (y_now[15] != raw_now[15])) begin
                    y_now = raw_now;
                end
                y_out <= y_now;
                y_valid <= 1'b1;

                if (ADAPT_ENABLE && ref_sym_valid && (upd_cnt < MAX_UPDATES)) begin
                    if (adapt_cnt == ADAPT_DECIM-1) begin
                        adapt_cnt <= 16'd0;
                        d_now = ref_sym ? 16'sd64 : -16'sd64;
                        e_now = d_now - y_now;
                        x0_sq = x_in * x_in;
                        x1_sq = x0 * x0;
                        x2_sq = x1 * x1;
                        den_now = x0_sq + x1_sq + x2_sq + DEN_EPS;

                        n0 = MU_NUM * e_now * x_in;
                        n1 = MU_NUM * e_now * x0;
                        n2 = MU_NUM * e_now * x1;

                        step0 = n0 / den_now;
                        step1 = n1 / den_now;
                        step2 = n2 / den_now;
                        if (step0 > MAX_STEP) step0 = MAX_STEP;
                        if (step0 < -MAX_STEP) step0 = -MAX_STEP;
                        if (step1 > MAX_STEP) step1 = MAX_STEP;
                        if (step1 < -MAX_STEP) step1 = -MAX_STEP;
                        if (step2 > MAX_STEP) step2 = MAX_STEP;
                        if (step2 < -MAX_STEP) step2 = -MAX_STEP;

                        w0_dbg <= w0_dbg; // keep main tap fixed for stability
                        w1_dbg <= clip12(w1_dbg + step1);
                        w2_dbg <= clip12(w2_dbg + step2);
                        upd_cnt <= upd_cnt + 16'd1;
                    end else begin
                        adapt_cnt <= adapt_cnt + 16'd1;
                    end
                end
            end
        end
    end
endmodule


