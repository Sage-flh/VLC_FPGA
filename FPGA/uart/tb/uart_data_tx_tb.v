module uart_data_tx_tb();

	parameter DATA_WIDTH = 32;
	parameter MSB_FIRST = 0;

	reg Clk;
	reg Rst_n;
	
	reg [DATA_WIDTH - 1 : 0]data;
	reg send_en;
	wire uart_tx;
	wire Tx_Done;
	wire uart_state;
	integer tx_done_cnt;
	reg [31:0] pass_flag;

	uart_data_tx
	#(
		.DATA_WIDTH(DATA_WIDTH),
		.MSB_FIRST(MSB_FIRST)
	)
	uart_data_tx(
		.Clk(Clk),
		.Rst_n(Rst_n),
		.data(data),
		.send_en(send_en),   
		.Baud_Set(3'd4),  
		.uart_tx(uart_tx),  
		.Tx_Done(Tx_Done),   
		.uart_state(uart_state)
	);
	
	
	initial Clk = 1;
	always #10 Clk = !Clk;
	
	initial begin
		Rst_n = 0;
		data = 0;
		send_en = 0;
		tx_done_cnt = 0;
		pass_flag = 0;
		#201;
		Rst_n = 1;
		#2000;
		data = 32'h01234567;
		send_en = 1;
		#20;
		send_en = 0;
		#20;
		@(posedge Tx_Done);
		tx_done_cnt = tx_done_cnt + 1;
		#1;
		if(tx_done_cnt == 1) pass_flag[0] = 1'b1;
		data = 32'h12345678;
		send_en = 1;
		#20;
		send_en = 0;
		#20;
		@(posedge Tx_Done);
		tx_done_cnt = tx_done_cnt + 1;
		#1;	
		if(tx_done_cnt == 2) pass_flag[1] = 1'b1;
		data = 32'h23456789;
		send_en = 1;
		#20;
		send_en = 0;
		#20;
		@(posedge Tx_Done);
		tx_done_cnt = tx_done_cnt + 1;
		#1;
		if(tx_done_cnt == 3) pass_flag[2] = 1'b1;
		#2000;
		if (tx_done_cnt == 3 && pass_flag[2]) begin
			$display("[UART_TX_TB][PASS] tx_done_cnt=%0d", tx_done_cnt);
		end else begin
			$display("[UART_TX_TB][FAIL] tx_done_cnt=%0d", tx_done_cnt);
		end
		$finish;		
	end

endmodule
