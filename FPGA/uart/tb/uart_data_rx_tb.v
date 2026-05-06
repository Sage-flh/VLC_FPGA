module uart_data_rx_tb();

    parameter DATA_WIDTH = 32;
    parameter MSB_FIRST = 0;

    reg Clk;
    reg Rst_n;
    
    reg [DATA_WIDTH - 1 : 0]data;
    wire [DATA_WIDTH - 1 : 0]rx_data;
    reg send_en;
    wire uart_tx;
    wire uart_rx;
    wire Tx_Done;
    wire uart_state;
    wire Rx_Done;
    wire timeout_flag;

    integer rx_done_cnt;
    integer fail_cnt;
    reg [31:0] exp_data [0:2];
    
    assign uart_rx = uart_tx;
    
    // generate input stream for uart_data_rx
    uart_data_tx
    #(
        .DATA_WIDTH(DATA_WIDTH),
        .MSB_FIRST(MSB_FIRST)
    )
    u_uart_data_tx(
        .Clk(Clk),
        .Rst_n(Rst_n),
        .data(data),
        .send_en(send_en),
        .Baud_Set(3'd4),
        .uart_tx(uart_tx),
        .Tx_Done(Tx_Done),
        .uart_state(uart_state)
    );

    uart_data_rx
    #(
        .DATA_WIDTH(DATA_WIDTH),
        .MSB_FIRST(MSB_FIRST)
    )
    u_uart_data_rx(
        .Clk(Clk),
        .Rst_n(Rst_n),
        .uart_rx(uart_rx),
        .data(rx_data),
        .Rx_Done(Rx_Done),
        .timeout_flag(timeout_flag),
        .Baud_Set(3'd4)
    );
    
    initial Clk = 1'b1;
    always #10 Clk = ~Clk;

    initial begin
        Rst_n = 1'b0;
        data = 0;
        send_en = 1'b0;
        rx_done_cnt = 0;
        fail_cnt = 0;

        exp_data[0] = 32'h12345678;
        exp_data[1] = 32'h87654321;
        exp_data[2] = 32'h24680135;

        #201;
        Rst_n = 1'b1;

        #2000;
        data = exp_data[0];
        send_en = 1'b1;
        #20;
        send_en = 1'b0;
        @(posedge Rx_Done);
        #1;
        if (rx_data !== exp_data[0]) begin
            fail_cnt = fail_cnt + 1;
            $display("[UART_RX_TB] mismatch#0 rx=0x%08h exp=0x%08h", rx_data, exp_data[0]);
        end
        rx_done_cnt = rx_done_cnt + 1;

        #1000000;
        data = exp_data[1];
        send_en = 1'b1;
        #20;
        send_en = 1'b0;
        @(posedge Rx_Done);
        #1;
        if (rx_data !== exp_data[1]) begin
            fail_cnt = fail_cnt + 1;
            $display("[UART_RX_TB] mismatch#1 rx=0x%08h exp=0x%08h", rx_data, exp_data[1]);
        end
        rx_done_cnt = rx_done_cnt + 1;

        #1000000;
        data = exp_data[2];
        send_en = 1'b1;
        #20;
        send_en = 1'b0;
        @(posedge Rx_Done);
        #1;
        if (rx_data !== exp_data[2]) begin
            fail_cnt = fail_cnt + 1;
            $display("[UART_RX_TB] mismatch#2 rx=0x%08h exp=0x%08h", rx_data, exp_data[2]);
        end
        rx_done_cnt = rx_done_cnt + 1;

        #1000;
        if (rx_done_cnt == 3 && fail_cnt == 0 && !timeout_flag) begin
            $display("[UART_RX_TB][PASS] rx_done_cnt=%0d", rx_done_cnt);
        end else begin
            $display("[UART_RX_TB][FAIL] rx_done_cnt=%0d fail_cnt=%0d timeout=%0d", rx_done_cnt, fail_cnt, timeout_flag);
        end
        $finish;
    end

    initial begin
        #20000000;
        $display("[UART_RX_TB][TIMEOUT]");
        $finish;
    end

endmodule

