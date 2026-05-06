module np_cmd_gen #(
    parameter CMD_W = 8
)(
    input  wire             clk,
    input  wire             rst_n,
    input  wire             trigger,
    input  wire [CMD_W-1:0] sw_data,
    input  wire             cmd_ready,
    output reg              cmd_valid,
    output reg  [CMD_W-1:0] cmd_data
);
    reg trig_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            trig_d    <= 1'b0;
            cmd_valid <= 1'b0;
            cmd_data  <= {CMD_W{1'b0}};
        end else begin
            trig_d    <= trigger;
            cmd_valid <= 1'b0;

            if (trigger && !trig_d && cmd_ready) begin
                cmd_valid <= 1'b1;
                cmd_data  <= sw_data;
            end
        end
    end
endmodule

