module cmd_gen #(
    parameter CMD_W = 8
)(
    input  wire             clk,
    input  wire             rst_n,
    input  wire             trigger,      // 触发发送（按键或上层脉冲）
    input  wire [CMD_W-1:0] sw_data,      // 拨码输入
    input  wire             cmd_ready,    // 下游可接收
    output reg              cmd_valid,    // 1拍有效
    output reg  [CMD_W-1:0] cmd_data
);
    reg trigger_d;
    wire trigger_rise = trigger & ~trigger_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            trigger_d <= 1'b0;
        end else begin
            trigger_d <= trigger;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cmd_valid <= 1'b0;
            cmd_data  <= {CMD_W{1'b0}};
        end else begin
            cmd_valid <= 1'b0;
            if (trigger_rise && cmd_ready) begin
                cmd_data  <= sw_data;
                cmd_valid <= 1'b1;
            end
        end
    end
endmodule

