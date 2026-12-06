Design Specifications for a Synchronous FIFO (v0.1)

1. Overview
A synchronous FIFO buffer. It stores data words in circular memory and returns them in the order they were written. Reads and writes share a single clock (hence why it is synchronous).

2. Parameters

`DATA_WIDTH`: 8, i.e., Width of each stored word, in bits 
`DEPTH`: 16, i.e., Number of words the FIFO can hold 

Derived widths:
- Pointer width: `$clog2(DEPTH)` bits
- Count width: `$clog2(DEPTH+1)` bits. The count must reach `DEPTH`, so it needs one more bit than a pointer.

3. Ports

| Port | Direction | Width | Description |
| `clk` | input | 1 | Clock |
| `rst` | input | 1 | Synchronous reset |
| `wr_en` | input | 1 | Write request |
| `wr_data` | input | `DATA_WIDTH` | Data to be written |
| `rd_en` | input | 1 | Read request |
| `rd_data` | output | `DATA_WIDTH` | Data read from the FIFO |
| `full` | output | 1 | FIFO holds `DEPTH` words |
| `empty` | output | 1 | FIFO holds no words |
| `overflow` | output | 1 | A write was refused because the FIFO was full |
| `underflow` | output | 1 | A read was refused because the FIFO was empty |
| `count` | output | `$clog2(DEPTH+1)` | Number of words currently stored |

4. Architecture
- A memory array of `DEPTH` words.
- A write pointer to the next free slot, and a read pointer to the oldest stored word. Both wrap from `DEPTH-1` back to 0.
- An occupancy counter that increments on an accepted write and decrements on an accepted read. `full` is `count == DEPTH`; `empty` is `count == 0`.

5. Reset
Reset is synchronous: when `rst` is high at a rising clock edge, the pointers, the count, and the `overflow` and `underflow` flags are all cleared.

| State | wr_en | rd_en | Write | Read | Count change |
|---|---|---|---|---|---|
| Empty | 1 | 0 | accepted | none | +1 |
| Empty | 0 | 1 | none | refused, `underflow` pulses | 0 |
| Empty | 1 | 1 | accepted | refused, `underflow` pulses | +1 |
| Partial | 1 | 0 | accepted | none | +1 |
| Partial | 0 | 1 | none | accepted | -1 |
| Partial | 1 | 1 | accepted | accepted | 0 |
| Full | 1 | 0 | refused, `overflow` pulses | none | 0 |
| Full | 0 | 1 | none | accepted | -1 |
| Full | 1 | 1 | accepted | accepted | 0 |

6. Design decisions
- Overflow policy: a write to a full FIFO is dropped and does not overwrite stored data. This preserves the guarantee that every accepted word is read out in order.
- Underflow policy: a read from an empty FIFO is refused; `rd_data` is not meaningful when `empty` is high.
- Error flags: `overflow` and `underflow` are registered, so they pulse for one cycle, one cycle after the refused request.
- Full with simultaneous read and write: both are accepted, so the count is unchanged. The write logic therefore depends on `rd_en`.
- Empty with simultaneous read and write: the write is accepted and the read is refused. Data is never passed straight through.
- Full/empty method: an occupancy counter. (Alternatives considered: an extra pointer bit, or leaving one slot unused.)
- Valid configurations: `DEPTH >= 2`. Non-power-of-two depths are supported because the pointers wrap explicitly at `DEPTH-1`.

7. Read timing
`rd_data` always shows the oldest stored word, with no clock delay. A read only advances the read pointer.

8. Open items
- The memory contents are not reset, so `rd_data` is only meaningful when `empty` is 0.

9. Status
RTL implemented and verified in simulation. See `README.md`, `docs/verification_report.md` and `docs/synthesis_report.md`.
