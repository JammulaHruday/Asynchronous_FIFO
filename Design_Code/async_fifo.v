module async_fifo(wr_clk,rd_clk,rst,data_i,data_o,wr_valid,rd_valid,fifo_full,fifo_empty,wr_error,rd_error);

parameter DEPTH = 16;
parameter WIDTH = 8;
parameter PTR_SIZE = $clog2(DEPTH);

input wr_clk,rd_clk,rst;
input [WIDTH-1:0] data_i;
output reg [WIDTH-1:0] data_o;
input wr_valid,rd_valid;
output fifo_full,fifo_empty;
output wr_error,rd_error;

//Internal variables
reg [WIDTH-1:0] mem [DEPTH-1:0];
reg [PTR_SIZE:0] wr_bin_ptr,rd_bin_ptr;
//variables for gray code synchronization
wire [PTR_SIZE:0] wr_gray_ptr,rd_gray_ptr;
reg [PTR_SIZE:0] rd_clk_wr_gray_ptr_t,rd_clk_wr_gray_ptr;
reg [PTR_SIZE:0] wr_clk_rd_gray_ptr_t,wr_clk_rd_gray_ptr;

//gray code logic
assign wr_gray_ptr = wr_bin_ptr ^ (wr_bin_ptr >> 1);
assign rd_gray_ptr = rd_bin_ptr ^ (rd_bin_ptr >> 1);

//logic for fifo full and empty
assign fifo_full = (wr_clk_rd_gray_ptr[PTR_SIZE-2:0] == wr_gray_ptr[PTR_SIZE-2:0]) && (wr_clk_rd_gray_ptr[PTR_SIZE] != wr_gray_ptr[PTR_SIZE]) && (wr_clk_rd_gray_ptr[PTR_SIZE-1] != wr_gray_ptr[PTR_SIZE-1]);
assign fifo_empty = rd_clk_wr_gray_ptr == rd_gray_ptr;

//logic for write and read error
assign wr_error = wr_valid && fifo_full;
assign rd_error = rd_valid && fifo_empty;

//logic for asynchronous fifo write
always @(posedge wr_clk or posedge rst)begin
	if (rst)begin
		wr_bin_ptr <= 0;
	end
	else begin
		if(wr_valid && !fifo_full)begin
			mem[wr_bin_ptr[PTR_SIZE-1:0]] <= data_i;
			wr_bin_ptr <= wr_bin_ptr + 1'b1;
		end
	end
end

//logic for asynchronous fifo read
always @(posedge rd_clk or posedge rst) begin
	if(rst)begin
		rd_bin_ptr <= 0;
		data_o <= 0;
	end
	else begin
		if(rd_valid && !fifo_empty)begin
			data_o <= mem[rd_bin_ptr[PTR_SIZE-1:0]];
			rd_bin_ptr <= rd_bin_ptr + 1'b1;
		end
	end
end

//read pointer synchronising with write clock
always @(posedge wr_clk or posedge rst)begin
	if(rst) begin
		wr_clk_rd_gray_ptr_t <= 0;
		wr_clk_rd_gray_ptr <= 0;
	end
	else begin
		wr_clk_rd_gray_ptr_t <= rd_gray_ptr;
		wr_clk_rd_gray_ptr <= wr_clk_rd_gray_ptr_t;
	end
end

//write pointer synchronising with read clock
always @(posedge rd_clk or posedge rst)begin
	if(rst) begin
		rd_clk_wr_gray_ptr_t <= 0;
		rd_clk_wr_gray_ptr <= 0;
	end
	else begin
		rd_clk_wr_gray_ptr_t <= wr_gray_ptr;
		rd_clk_wr_gray_ptr <= rd_clk_wr_gray_ptr_t;
	end
end

endmodule
