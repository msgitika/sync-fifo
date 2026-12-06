# Synthesis Report: Synchronous FIFO

## 1. What this report covers

Synthesis converts the RTL into a netlist of real hardware building blocks. This report records two flows run on `rtl/sync_fifo.v`:

1. **Generic synthesis** with Yosys (technology-independent gates and flip-flops), to measure register usage and logic size.
2. **FPGA synthesis and place and route** for a Lattice iCE40 HX8K, to measure FPGA resource use and a maximum clock frequency estimate.

Raw reports are in `synth/`.

## 2. Tools

| Tool | Version |
|---|---|
| Yosys | 0.71+164 (git sha1 9e75a4385) |
| nextpnr-ice40 | nextpnr-0.11.1-144-g2b232794 |
| Distribution | YosysHQ OSS CAD Suite (Windows x64) |

## 3. Commands

Generic synthesis (default 16 x 8):

```
yosys -l synth_d16_w8.log -p "read_verilog -sv rtl/sync_fifo.v; synth -top sync_fifo; stat"
```

Other configurations insert `chparam -set DEPTH <n> sync_fifo;` or `chparam -set DATA_WIDTH <n> sync_fifo;` after `read_verilog`.

FPGA flow:

```
yosys -l ice_d16_w8.log -p "read_verilog -sv rtl/sync_fifo.v; synth_ice40 -top sync_fifo -json fifo_d16_w8.json"
nextpnr-ice40 --hx8k --package ct256 --json fifo_d16_w8.json --freq 50 --pcf-allow-unconstrained
```

## 4. Generic synthesis results

| Configuration | Memory flip-flops | Control flip-flops | Total flip-flops | `$_MUX_` | Total cells |
|---|---|---|---|---|---|
| 16 x 8 | 128 | 19 | 147 | 106 | 386 |
| 32 x 8 | 256 | 23 | 279 | 176 | 798 |
| 16 x 16 | 256 | 19 | 275 | not recorded | not recorded |

Cell-type breakdown of the flip-flops (`$_DFFE_PP_` / `$_SDFFE_PP0P_` / `$_SDFF_PP0_`):

| Configuration | Memory (enable, no reset) | Pointers and count (enable, sync reset) | Flags and read-address register (sync reset) |
|---|---|---|---|
| 16 x 8 | 128 | 13 | 6 |
| 32 x 8 | 256 | 16 | 7 |
| 16 x 16 | 256 | 13 | 6 |

### Observations

- **Register count matches the design.** For 16 x 8 the code describes 128 (memory) + 4 + 4 (pointers) + 5 (count) + 2 (flags) = 143 registers. Yosys reports 147; the extra 4 flip-flops are a registered copy of the read address created when the tool rebuilds the memory (a 4-bit register for depth 16, 5-bit for depth 32).
- **Width scaling:** doubling the data width doubles the memory flip-flops and leaves the pointers and count unchanged, since those depend only on the depth.
- **Depth scaling:** doubling the depth doubles the memory flip-flops and widens the pointers and count by one bit each. Total cells grow slightly more than twofold because the read multiplexer and write-enable decoding grow with depth.
- **Synchronous reset** appears as `SDFF` cells on the pointers, count and flags. The memory array has no reset, consistent with the specification.
- **Multiplexers:** most of the `$_MUX_` cells are the read multiplexer that selects one of `DEPTH` words.

Cell counts are in Yosys's generic gate library. They indicate relative size, not area in a specific technology.

## 5. FPGA results (iCE40 HX8K, 50 MHz target)

| Configuration | Logic cells | Block RAMs | Max frequency |
|---|---|---|---|
| 16 x 8 | 67 / 7680 | 1 / 32 | 162.60 MHz |
| 32 x 8 | 74 / 7680 | 1 / 32 | 163.83 MHz |
| 16 x 16 | 83 / 7680 | 1 / 32 | 177.46 MHz |

The frequency is the last "Max frequency" line reported by nextpnr for each run, which I take to be the post-routing figure.

### Observations

- On this target the memory array is inferred into a **block RAM**, so depth and width add little logic. The registered read address that the generic flow showed as extra flip-flops is absorbed into the block RAM.
- The frequency is roughly 160 to 177 MHz across the three configurations, comfortably above the 50 MHz target. The differences are within normal run-to-run variation of place and route and should not be read as a trend.

## 6. Architecture changes: FPGA versus ASIC

- **FPGA:** memories map onto dedicated block RAM, so a deep FIFO costs few logic cells, as seen above.
- **ASIC:** there are no ready-made RAM blocks. Small FIFOs are typically built from flip-flops and multiplexers (as in the generic flow). Larger ones use an SRAM macro or register file from a memory compiler, with the pointer, counter and flag logic remaining much as in this design.

## 7. Limitations

- Frequency figures come from one place-and-route run per configuration on one device, with unconstrained I/O pins and a 50 MHz target. They vary with the tool version and the seed, and they are not measurements on hardware.
- No ASIC synthesis or static timing analysis was performed.
- The synthesised netlists were not re-simulated against the RTL.
- Generic cell counts are not areas in a specific technology library.
- Depth 8 was not synthesised.
