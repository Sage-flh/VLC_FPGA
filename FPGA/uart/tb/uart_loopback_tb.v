`timescale 1ns / 1ps

module uart_loopback_tb();

    parameter DATA_WIDTH = 256;
    parameter MSB_FIRST = 0;

    reg Clk;
    reg Rst_n;
    wire uart_rx;
    wire [2:0]led;
    wire uart_tx;

    reg [DATA_WIDTH - 1 : 0]data;
    reg send_en;
    wire uart_tx_test;
    wire Tx_Done_test;
    wire uart_state_test;

    wire [DATA_WIDTH-1:0] loopback_rx_data;
    wire loopback_rx_done;
    wire loopback_timeout;

    integer frame_cnt;
    integer fail_cnt;

    reg [DATA_WIDTH-1:0] exp_data [0:2];

    assign uart_rx = uart_tx_test;

    // source data generator
    uart_data_tx
    #(
        .DATA_WIDTH(DATA_WIDTH),
        .MSB_FIRST(MSB_FIRST)
    )
    u_uart_data_tx_src(
        .Clk(Clk),
        .Rst_n(Rst_n),
        .data(data),
        .send_en(send_en),
        .Baud_Set(3'd4),
        .uart_tx(uart_tx_test),
        .Tx_Done(Tx_Done_test),
        .uart_state(uart_state_test)
    );

    // DUT
    uart_loopback
    #(
        .DATA_WIDTH(DATA_WIDTH),
        .MSB_FIRST(MSB_FIRST)
    )
    u_uart_loopback(
        .Clk(Clk),
        .Rst_n(Rst_n),
        .uart_rx(uart_rx),
        .led(led),
        .uart_tx(uart_tx)
    );

    // decode DUT uart_tx and check content
    uart_data_rx
    #(
        .DATA_WIDTH(DATA_WIDTH),
        .MSB_FIRST(MSB_FIRST)
    )
    u_uart_data_rx_chk(
        .Clk(Clk),
        .Rst_n(Rst_n),
        .uart_rx(uart_tx),
        .data(loopback_rx_data),
        .Rx_Done(loopback_rx_done),
        .timeout_flag(loopback_timeout),
        .Baud_Set(3'd4)
    );

    initial Clk = 1'b1;
    always #10 Clk = ~Clk;

    initial begin
        Rst_n = 1'b0;
        data = 0;
        send_en = 1'b0;
        frame_cnt = 0;
        fail_cnt = 0;

        exp_data[0] = 256'h890abcdef12312345abcdef674567890cba0987654fed365432121fedcba0987;
        exp_data[1] = 256'hcba0987654fed365432121fedcba0987ba09876fe321dc54b321dc6fe54a0978;
        exp_data[2] = 256'h890abcdef123123454fed365432121fedcba09875abcdef674567890cba09876;

        #201;
        Rst_n = 1'b1;

        #2000;
        data = exp_data[0];
        send_en = 1'b1;
        #20;
        send_en = 1'b0;
        @(posedge loopback_rx_done);
        if (loopback_rx_data !== exp_data[0]) begin
            fail_cnt = fail_cnt + 1;
            $display("[UART_LB_TB] mismatch#0");
        end
        frame_cnt = frame_cnt + 1;

        #1000000;
        data = exp_data[1];
        send_en = 1'b1;
        #20;
        send_en = 1'b0;
        @(posedge loopback_rx_done);
        if (loopback_rx_data !== exp_data[1]) begin
            fail_cnt = fail_cnt + 1;
            $display("[UART_LB_TB] mismatch#1");
        end
        frame_cnt = frame_cnt + 1;

        #1000000;
        data = exp_data[2];
        send_en = 1'b1;
        #20;
        send_en = 1'b0;
        @(posedge loopback_rx_done);
        if (loopback_rx_data !== exp_data[2]) begin
            fail_cnt = fail_cnt + 1;
            $display("[UART_LB_TB] mismatch#2");
        end
        frame_cnt = frame_cnt + 1;

        #1000;
        if (frame_cnt == 3 && fail_cnt == 0 && !loopback_timeout) begin
            $display("[UART_LB_TB][PASS] frame_cnt=%0d", frame_cnt);
        end else begin
            $display("[UART_LB_TB][FAIL] frame_cnt=%0d fail_cnt=%0d timeout=%0d", frame_cnt, fail_cnt, loopback_timeout);
        end

        $finish;
    end

    initial begin
        #30000000;
        $display("[UART_LB_TB][TIMEOUT]");
        $finish;
    end

endmodule

