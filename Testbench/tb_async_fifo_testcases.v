`include "../Design_Code/async_fifo.v"
module tb;

parameter TP_WRITE = 10;
parameter TP_READ = 14;

parameter DEPTH = 16;
parameter WIDTH = 8;
parameter PTR_SIZE = $clog2(DEPTH);

reg wr_clk,rd_clk,rst;
reg [WIDTH-1:0] data_i;
wire [WIDTH-1:0] data_o;
reg wr_valid,rd_valid;
wire fifo_full,fifo_empty;
wire wr_error,rd_error;

integer i,j;

reg [8*25:1] testname;

async_fifo #(.DEPTH(DEPTH),.WIDTH(WIDTH),.PTR_SIZE(PTR_SIZE)) dut (wr_clk,rd_clk,rst,data_i,data_o,wr_valid,rd_valid,fifo_full,fifo_empty,wr_error,rd_error);

initial begin
	wr_clk = 0;
	forever #(TP_WRITE/2) wr_clk = ~wr_clk; 
end

initial begin
	rd_clk = 0;
	forever #(TP_READ/2) rd_clk = ~rd_clk; 
end

initial begin
	$value$plusargs("testname=%s",testname);
	rst = 0;
	wr_valid = 0;
	rd_valid = 0;
	data_i = 0;
	reset_fifo();
	case(testname)
		"test_overflow" : begin
				write_fifo(DEPTH+1);
		end
		"test_underflow" : begin
				write_fifo(DEPTH);
				read_fifo(DEPTH+1);
		end
		"test_concurrent_wr_rd" : begin
				fork
					write_fifo(DEPTH);
					read_fifo(DEPTH);
				join
		end

	endcase
	$finish;
end

task reset_fifo();
begin
	rst = 1;
	repeat (2) @(negedge wr_clk);
	repeat (1) @(negedge rd_clk);
	rst = 0;
end
endtask

task write_fifo(input integer num_writes);
begin
	for(i=0;i<num_writes;i=i+1)begin
		@(negedge wr_clk);
		wr_valid = 1;
		data_i = $random;
		@(posedge wr_clk);
		#1;
		$display("time=%0t write[%0d] data=%0d full=%b error=%b",$time, i, data_i, fifo_full, wr_error);
	end
	@(negedge wr_clk);
	wr_valid = 0;
	data_i = 0;
	@(posedge wr_clk);
end
endtask

task read_fifo(input integer num_reads);
begin
	for(j=0;j<num_reads;j=j+1)begin
		@(negedge rd_clk);
		rd_valid = 1;
		@(posedge rd_clk);
		#1;
		$display("TIME=%0t READ[%0d] data=%0d empty=%b error=%b",$time,j,data_o,fifo_empty,rd_error);
	end
	@(negedge rd_clk);
	rd_valid = 0;
	@(posedge rd_clk);
end
endtask

endmodule
