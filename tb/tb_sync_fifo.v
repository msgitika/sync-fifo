module tb;

parameter DATA_WIDTH = 8;
parameter DEPTH      = 16;
integer i,j;
reg clk = 0;
reg rst;
reg wr_en;
reg rd_en;
reg [DATA_WIDTH-1:0] wr_data = 0;
wire [DATA_WIDTH-1:0] rd_data;
wire full;
wire empty;
wire overflow; 
wire underflow; 
wire [$clog2(DEPTH+1)-1:0]  count;
integer cov_full = 0, cov_empty = 0;
integer cov_full_both = 0, cov_empty_both = 0;
integer cov_ovf = 0, cov_unf = 0;

sync_fifo #(.DATA_WIDTH(DATA_WIDTH), .DEPTH(DEPTH)) dut(.clk(clk), .rst(rst), .wr_en(wr_en), .rd_en(rd_en), .wr_data(wr_data), .rd_data(rd_data), .full(full), .empty(empty), .overflow(overflow), .underflow(underflow), .count(count)); 
fifo_assertions #(.DEPTH(DEPTH)) chk (
    .clk(clk), .rst(rst), .wr_en(wr_en), .rd_en(rd_en),
    .full(full), .empty(empty), .overflow(overflow), .underflow(underflow),
    .count(count), .wr_ptr(dut.wr_ptr), .rd_ptr(dut.rd_ptr)
);

task cycle(input w, input r, input [DATA_WIDTH-1:0] d);
begin
    @(negedge clk);
    wr_en   = w;
    rd_en   = r;
    wr_data = d;
end
endtask

reg [DATA_WIDTH-1:0] model [$]; 
reg wr_exp, rd_exp;
reg [DATA_WIDTH-1:0] exp_data;
reg exp_unf, exp_ovf;

always @(posedge clk) begin
    if (rst) begin
        model.delete(); 
	exp_unf =0; 
	exp_ovf=0;
    end
    else begin
        wr_exp = wr_en && (model.size() != DEPTH || rd_en == 1);
        rd_exp = rd_en && (model.size() != 0);

	exp_ovf = wr_en && !wr_exp;   
	exp_unf = rd_en && !rd_exp;

        if (rd_exp) begin
    exp_data = model.pop_front();
    if (rd_data !== exp_data)
        $display("FAIL: read %h, expected %h", rd_data, exp_data);
end
      
        if (wr_exp) model.push_back(wr_data);
    end
end

always @(negedge clk) begin
    if (count !== model.size())       $display("FAIL: count = %0d, expected %0d", count, model.size());
    if (empty !== (model.size() == 0)) $display("FAIL: empty = %b", empty);
    if (full  !== (model.size() == DEPTH)) $display("FAIL: full = %b", full);
    if (overflow  !== exp_ovf) $display("FAIL: overflow = %b, expected %b", overflow, exp_ovf);
    if (underflow !== exp_unf) $display("FAIL: underflow = %b, expected %b", underflow, exp_unf);
end

always @(posedge clk) begin
    if (!rst) begin
        if (full)                       cov_full       = cov_full + 1;
        if (empty)                      cov_empty      = cov_empty + 1;
        if (full  && wr_en && rd_en)    cov_full_both  = cov_full_both + 1;
        if (empty && wr_en && rd_en)    cov_empty_both = cov_empty_both + 1;
        if (full  && wr_en && !rd_en)   cov_ovf        = cov_ovf + 1;
        if (empty && rd_en)             cov_unf        = cov_unf + 1;
    end
end

always #5 clk = ~clk;      
    initial begin
        rst = 1;
	wr_en = 0;
	rd_en = 0;
        #20;                    
        rst = 0;
        cycle(1, 0, 8'hA5);
        cycle(0, 0, 0);
	if (count !== 1)        $display("FAIL: count = %0d", count);
else                    $display("PASS: count is 1");

if (empty !== 0)        $display("FAIL: empty = %b", empty);
else                    $display("PASS: empty is 0");

if (rd_data !== 8'hA5)  $display("FAIL: rd_data = %h", rd_data);
else                    $display("PASS: rd_data is A5");

cycle(0, 1, 0);
cycle(0, 0, 0);

if (count !== 0)  $display("FAIL: count = %0d", count);
else              $display("PASS: count is 0");

if (empty !== 1)  $display("FAIL: empty = %b", empty);
else              $display("PASS: empty is 1");
for (i = 0; i < DEPTH; i = i + 1)
            cycle(1, 0, i);
        cycle(0, 0, 0);
        @(negedge clk);
if (full!== 1) $display("FAIL: full = %b", full);
else $display("PASS: full is 1"); 

cycle(1, 0, 8'hFF);
cycle(0, 0, 0);

if (overflow !== 1) $display("FAIL: overflow = %b", overflow); 
else $display("PASS: overflow = 1"); 
@(negedge clk);
if (overflow !== 0) $display("FAIL: overflow = %b", overflow); 
else $display("PASS: overflow = 0");
for (i = 0; i < DEPTH; i = i + 1)
    cycle(0, 1, 0);
cycle(0, 0, 0);
@(negedge clk);
if (empty !== 1) $display("FAIL: empty = %b", empty);
else $display("PASS: empty is 1");

cycle(0, 1, 0); 
cycle(0, 0, 0);
if (underflow !== 1) $display("FAIL: underflow = %b", underflow);
else $display("PASS: underflow = 1");

@(negedge clk);

if (underflow !== 0) $display("FAIL: underflow = %b", underflow);
else $display("PASS: underflow = 0");

cycle(1, 1, 8'h55); 
cycle(0, 0, 0);

if (count !== 1) $display("FAIL: count = %b", count);
else $display("PASS: empty+both, count is 1");
if (underflow !== 1) $display("FAIL: underflow = %b", underflow);
else $display("PASS: empty+both, underflow is pulsed");

cycle(1, 0, 8'h01);
cycle(1, 0, 8'h02);
cycle(0, 0, 0);               // count is now 3
cycle(1, 1, 8'h66);
cycle(0, 0, 0);
if (count !== 3) $display("FAIL: count = %0d", count);
else             $display("PASS: partial+both, count unchanged");

for (i = 0; i < DEPTH; i = i + 1)   // drain (extra reads just cause underflow pulses)
    cycle(0, 1, 0);
cycle(0, 0, 0);
for (i = 0; i < DEPTH; i = i + 1)   // fill
    cycle(1, 0, i);
cycle(0, 0, 0);
cycle(1, 1, 8'h77);
cycle(0, 0, 0);
if (full !== 1)       $display("FAIL: full = %b", full);
else                  $display("PASS: full+both, still full");
if (overflow !== 0)   $display("FAIL: overflow = %b", overflow);
else                  $display("PASS: full+both, no overflow");
if (count !== DEPTH)  $display("FAIL: count = %0d", count);
else                  $display("PASS: full+both, count is DEPTH");

for (i = 0; i < DEPTH; i = i + 1)   // empty it first
    cycle(0, 1, 0);
cycle(0, 0, 0);
for (i = 0; i < 10; i = i + 1) cycle(1, 0, i);   // move pointers to 10
for (i = 0; i < 10; i = i + 1) cycle(0, 1, 0);
cycle(0, 0, 0);
for (i = 0; i < DEPTH; i = i + 1) cycle(1, 0, 8'hC0 + i);  // wr_ptr wraps
cycle(0, 0, 0);
for (i = 0; i < DEPTH; i = i + 1) cycle(0, 1, 0);          // rd_ptr wraps
cycle(0, 0, 0);
@(negedge clk);
if (empty !== 1) $display("FAIL: rollover, empty = %b", empty);
else             $display("PASS: rollover");

for (j = 0; j < 3; j = j + 1) begin
    for (i = 0; i < DEPTH; i = i + 1) cycle(1, 0, i + j);
    cycle(0, 0, 0);
    for (i = 0; i < DEPTH; i = i + 1) cycle(0, 1, 0);
    cycle(0, 0, 0);
end
@(negedge clk);
if (empty !== 1) $display("FAIL: repeat, empty = %b", empty);
else             $display("PASS: repeated fill/drain");

for (i = 0; i < 5; i = i + 1) cycle(1, 0, i);
cycle(0, 0, 0);
@(negedge clk);
rst = 1;
@(negedge clk);
rst = 0;
if (count !== 0) $display("FAIL: count after reset = %0d", count);
else             $display("PASS: reset cleared count");
if (empty !== 1) $display("FAIL: empty after reset = %b", empty);
else             $display("PASS: reset made it empty");

for (i = 0; i < 5; i = i + 1) cycle(1, 0, i);
cycle(1, 0, 8'hEE);   // wr_en stays high from here
@(negedge clk);
rst = 1;              // reset asserted while wr_en is still 1
@(negedge clk);
rst   = 0;
wr_en = 0;            // stop writing at the same moment as releasing reset
if (count !== 0) $display("FAIL: reset+write, count = %0d", count);
else             $display("PASS: reset beats write");

// Random phase 1: write-heavy (tends to fill)
for (i = 0; i < 500; i = i + 1)
    cycle(($urandom % 100) < 80, ($urandom % 100) < 20, $urandom);

// Random phase 2: read-heavy (tends to empty)
for (i = 0; i < 500; i = i + 1)
    cycle(($urandom % 100) < 20, ($urandom % 100) < 80, $urandom);

// Random phase 3: balanced
for (i = 0; i < 500; i = i + 1)
    cycle($urandom % 2, $urandom % 2, $urandom);

cycle(0, 0, 0);
@(negedge clk);
$display("Random test finished");

$display("COVERAGE: full=%0d empty=%0d full+both=%0d empty+both=%0d overflow=%0d underflow=%0d",
         cov_full, cov_empty, cov_full_both, cov_empty_both, cov_ovf, cov_unf);

	#20;
        $finish;               
    end
initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
end
endmodule
