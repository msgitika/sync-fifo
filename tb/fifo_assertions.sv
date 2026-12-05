module fifo_assertions #(
    parameter DEPTH = 16
)(
    input clk,
    input rst,
    input wr_en,
    input rd_en,
    input full,
    input empty,
    input overflow,
    input underflow,
    input [$clog2(DEPTH+1)-1:0] count,
    input [$clog2(DEPTH)-1:0]   wr_ptr,
    input [$clog2(DEPTH)-1:0]   rd_ptr
 

);

reg prev_rst = 1, prev_wr_en = 0, prev_rd_en = 0;
    reg prev_full = 0, prev_empty = 1;
    reg [$clog2(DEPTH+1)-1:0] prev_count = 0;

always @(posedge clk) begin
        prev_rst   <= rst;
        prev_wr_en <= wr_en;
        prev_rd_en <= rd_en;
        prev_full  <= full;
        prev_empty <= empty;
        prev_count <= count;
    end

    always @(posedge clk) begin
        if (!rst) begin
            assert (count <= DEPTH)
                else $error("count exceeds DEPTH: %0d", count);
            assert (!(full && empty))
                else $error("full and empty both high");
            assert (full  === (count == DEPTH))
                else $error("full flag wrong, count = %0d", count);
            assert (empty === (count == 0))
                else $error("empty flag wrong, count = %0d", count);
            assert (wr_ptr < DEPTH)
		else $error("write pointer exceeds DEPTH: %0d", wr_ptr);
	    assert (rd_ptr < DEPTH)
		else $error("read pointer exceeds DEPTH: %0d", rd_ptr);
        end
    end

    always @(posedge clk) begin
        
        if (!rst && !prev_rst)
            assert (overflow === (prev_wr_en && prev_full && !prev_rd_en))
                else $error("overflow flag wrong");

   
        if (!rst && !prev_rst)
            assert (underflow === (prev_rd_en && prev_empty))
                else $error("underflow flag wrong");

        if (!rst && !prev_rst)
            assert (count === prev_count
                              + (prev_wr_en && (!prev_full || prev_rd_en))
                              - (prev_rd_en && !prev_empty))
                else $error("count did not track accepted operations");

       if (prev_rst)
            assert (count === 0 && empty === 1 && full === 0 &&
                    overflow === 0 && underflow === 0 &&
                    wr_ptr == 0 && rd_ptr == 0)
                else $error("state wrong after reset");
    end
endmodule
