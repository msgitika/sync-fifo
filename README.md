# sync-fifo
Parameterised Synchronous FIFO

A reusable, parameterised synchronous FIFO written in Verilog, with a self-checking SystemVerilog verification environment (scoreboard, random tests, assertions, coverage counters) and synthesis results from open-source tools.

The design is verified against a queue reference model, and synthesised with Yosys and nextpnr for an iCE40 FPGA.

Status: RTL, verification and synthesis analysis complete. Limitations are listed at the end.

Features:
Parameterisable data width (DATA_WIDTH) and depth (DEPTH, any value >= 2, including non-powers-of-two)
Occupancy counter with full and empty flags
Simultaneous read and write
Overflow and underflow protection
Synchronous reset
Correct pointer wraparound for any depth

Memory array: DEPTH words of DATA_WIDTH bits. The read side is always visible: rd_data shows the oldest stored word with no clock delay.
Pointers: write and read pointers are $clog2(DEPTH) bits wide and wrap explicitly at DEPTH-1, so non-power-of-two depths work.
Occupancy counter: $clog2(DEPTH+1) bits (one more than a pointer, because it must be able to hold DEPTH). It increments on an accepted write and decrements on an accepted read. full is count == DEPTH, empty is count == 0.

The occupancy counter was chosen to distinguish full from empty (equal pointers are ambiguous). Alternatives considered were an extra pointer bit, which needs a power-of-two depth for its simple form, and leaving one slot unused, which wastes storage.

Interface:
Port	Direction	Width	Description
clk	input	1	Clock
rst	input	1	Synchronous reset
wr_en	input	1	Write request
wr_data	input	DATA_WIDTH	Data to be written
rd_en	input	1	Read request
rd_data	output	DATA_WIDTH	Oldest stored word (valid when empty is 0)
full	output	1	FIFO holds DEPTH words
empty	output	1	FIFO holds no words
overflow	output	1	A write was refused because the FIFO was full (registered, one cycle)
underflow	output	1	A read was refused because the FIFO was empty (registered, one cycle)
count	output	$clog2(DEPTH+1)	Number of words currently stored
Behaviour

State is evaluated before the clock edge.

State	wr_en	rd_en	Write	Read	Count change
Empty	1	0	accepted	none	+1
Empty	0	1	none	refused, underflow pulses	0
Empty	1	1	accepted	refused, underflow pulses	+1
Partial	1	0	accepted	none	+1
Partial	0	1	none	accepted	-1
Partial	1	1	accepted	accepted	0
Full	1	0	refused, overflow pulses	none	0
Full	0	1	none	accepted	-1
Full	1	1	accepted	accepted	0

Design decisions:

Overflow policy: a write to a full FIFO is dropped, never overwriting stored data. This preserves the guarantee that every accepted word is read out in order.
Simultaneous read and write when full: both are accepted, because the read frees a slot in the same cycle. The write logic therefore depends on rd_en.
Simultaneous read and write when empty: the write is accepted and the read is refused. Data is never passed straight through.
Flag timing: overflow and underflow are registered, so they appear one cycle after the refused request and last one cycle.
Reset: clears the pointers, the count and the error flags. The memory contents are not reset; they become unreachable.
Verification

The testbench (tb/tb_sync_fifo.v) is self-checking and contains:

1. Reference-model scoreboard. A SystemVerilog queue models what the FIFO should hold. The model is written from the specification, not from the RTL internals. On every clock edge it predicts accepted writes and reads. The scoreboard checks:

    a. the data read out equals the oldest word in the model (catches wrong, missing, duplicated and misordered data)
    b. count, empty and full equal the values predicted by the model
    c. overflow and underflow equal their expected registered values

2. Directed tests. Twelve scenarios:

    a. Reset behaviour
    b. Single write and read
    c. Multiple writes
    d. FIFO full condition
    e. FIFO empty condition
    f. Overflow attempt
    g. Underflow attempt
    h. Simultaneous read and write (when empty, partially full, and full)
    i. Pointer rollover (with misaligned pointers)
    j. Repeated fill and drain
    k. Reset during operation (including reset asserted while wr_en is high)
    l. Different configurations, by overriding the testbench parameters (depth 12, which is not a power of two, and depth 32, run in addition to default 16 x 8)

3. Constrained-random tests. 1500 random cycles in three phases of 500 (write-heavy, read-heavy, balanced), with the scoreboard checking every cycle.

4. Assertions (tb/fifo_assertions.sv), checked on every clock edge:

    a. count never exceeds DEPTH
    b. full and empty are never both high
    c. full and empty agree with count
    d. write and read pointers stay below DEPTH
    e. overflow and underflow are high exactly when a write or read was refused in the previous cycle
    f. count changes only by accepted operations
    g. after reset, all state is cleared

5. Coverage counters. Counters record how often the interesting situations were reached. From one run of the full test (cycle counts, directed and random tests combined):

    a. Situation	Cycles
    b. FIFO full	463
    c. FIFO empty	401
    d. Write and read while full	83
    e. Write and read while empty	71
    f. Write attempted while full (overflow)	286
    g. Read attempted while empty (underflow)	303

All situations were exercised.

Result. The directed-test checks report PASS, and the scoreboard and assertions report no failures, for the default configuration and for the depth 12 and depth 32 runs. The checks were confirmed to be able to fail by deliberately injecting faults into the RTL (for example, a wrong empty definition) and observing the failures.

A waveform of the FIFO filling, rejecting an overflow attempt, and draining is in waveform.png.


Synthesis results:

Synthesised with Yosys. Cell counts are in Yosys's generic gate library, so they show relative size, not area in a specific technology.

Generic synthesis (Yosys synth)

Configuration	Flip-flops	Total generic cells
16 x 8	147	386
32 x 8	279	798
16 x 16	275	not recorded

For 16 x 8, 128 of the flip-flops are the memory array, 13 are the pointers and count (with synchronous reset and enable), and 6 are the error flags plus a 4-bit read-address register that Yosys creates when it maps the memory.

FPGA place and route (iCE40 HX8K, Yosys synth_ice40 and nextpnr, 50 MHz target)

Configuration	Logic cells	Block RAMs	Max frequency
16 x 8	67 / 7680	1 / 32	162.60 MHz
32 x 8	74 / 7680	1 / 32	163.83 MHz
16 x 16	83 / 7680	1 / 32	177.46 MHz

Notes:

On the FPGA target the memory array is inferred into a block RAM. In the generic flow the same RTL is built from flip-flops and multiplexers.
The maximum frequencies come from a place-and-route estimate with unconstrained I/O pins on a single run per configuration. They vary slightly with tool version and seed, so the differences between the three rows should not be read as a trend. The figures say this design comfortably exceeds 50 MHz on this device, nothing more.
Reports are in synth/.
FPGA versus ASIC

On an FPGA the memory maps onto dedicated block RAM, so depth costs very little logic. In an ASIC there are no ready-made RAM blocks. Small FIFOs are typically built from flip-flops (as in the generic run above), and larger ones use an SRAM macro or register file from a memory compiler, with the pointer and flag logic remaining much as written here.

How to run:

Tools used: Icarus Verilog 14.0 (devel), GTKWave, Yosys 0.71+164, nextpnr-ice40 0.11.1, from the YosysHQ OSS CAD Suite.

Simulate (default 16 x 8):

iverilog -g2012 -o sim.vvp rtl/sync_fifo.v tb/fifo_assertions.sv tb/tb_sync_fifo.v
vvp sim.vvp

Override the testbench parameters (for example, depth 12):

iverilog -g2012 -P tb.DEPTH=12 -o sim12.vvp rtl/sync_fifo.v tb/fifo_assertions.sv tb/tb_sync_fifo.v
vvp sim12.vvp

Look for failures only:

vvp sim.vvp | findstr /C:"ERROR" /C:"FAIL" /C:"finish"

View waveforms:

gtkwave dump.vcd

Generic synthesis:

yosys -l synth_d16_w8.log -p "read_verilog -sv rtl/sync_fifo.v; synth -top sync_fifo; stat"

FPGA synthesis and place and route:

yosys -l ice_d16_w8.log -p "read_verilog -sv rtl/sync_fifo.v; synth_ice40 -top sync_fifo -json fifo_d16_w8.json"
nextpnr-ice40 --hx8k --package ct256 --json fifo_d16_w8.json --freq 50 --pcf-allow-unconstrained

To change the configuration, add chparam -set DEPTH 32 sync_fifo; (or DATA_WIDTH) after read_verilog in the Yosys command.

Known limitations:
1. Concurrent SVA is not used. Icarus Verilog does not support assert property, so the assertions are written as clocked immediate assertions. Rules that span cycles use registered copies of previous values.
2. Coverage is counter-based, not tool-generated covergroup coverage, so there is no coverage database or percentage report.
3. No gate-level simulation. Verification was done on the RTL. The synthesised netlists were not re-simulated against it.
4. Timing figures are estimates from a single place-and-route run per configuration on one FPGA device, with unconstrained pins.
5. Parameter sweep is partial. Simulation was run for 16 x 8 (default), depth 12 and depth 32. Not every width and depth combination was simulated, and no tests for very small depths (below 4) are included, since some directed tests assume at least four words.
6. rd_data is only meaningful when empty is 0. The memory is not reset.
7. Single clock domain. There is no asynchronous (dual-clock) variant.
8. DEPTH must be at least 2.

Future improvements:
1. Asynchronous FIFO with Gray-coded pointers for clock-domain crossing
2. Registered-output variant for better timing and standard block RAM use
3. Almost-full and almost-empty thresholds
4. Optional overwrite-oldest mode (ring-buffer behaviour)
5. Concurrent SVA with Verilator or formal verification, and functional covergroups
6. Gate-level simulation of the synthesised netlist
7. Automated regression script covering a larger parameter sweep
8. UVM-style verification environment
