module sync_fifo #(
 parameter DATA_WIDTH = 8, 
 parameter DEPTH = 16
)(
input clk,
input rst,
input wr_en,
input rd_en,
input [DATA_WIDTH-1:0] wr_data,
output [DATA_WIDTH-1:0] rd_data,
output full, 
output empty,
output reg overflow, 
output reg underflow, 
output reg [$clog2(DEPTH+1)-1:0]  count

); 
reg [DATA_WIDTH-1:0]       mem [0:DEPTH-1];
reg [$clog2(DEPTH)-1:0]    wr_ptr;
reg [$clog2(DEPTH)-1:0]    rd_ptr;

assign rd_data = mem[rd_ptr];
assign full  = (count == DEPTH);
assign empty = (count == 0);

wire wr_ok = wr_en && (count != DEPTH || rd_en);
wire rd_ok = rd_en && (count != 0);

always @(posedge clk) begin
    if (rst) begin
        wr_ptr <= 0;
        rd_ptr <= 0;
        count  <= 0;
	overflow  <= 0;
        underflow <= 0;
    end
else begin
	overflow <= wr_en && !wr_ok;
        underflow <= rd_en && !rd_ok;
	if (wr_ok && !rd_ok) count <= count + 1; 
	else if (!wr_ok && rd_ok) count <= count - 1;

        if (wr_ok) begin
            mem[wr_ptr] <= wr_data;
            if (wr_ptr == DEPTH-1) wr_ptr<=0; 
            else wr_ptr <= wr_ptr +1;
        end
        if (rd_ok) begin 
            if (rd_ptr == DEPTH-1) rd_ptr<=0; 
            else rd_ptr <= rd_ptr +1;
        end
end
end 
endmodule
