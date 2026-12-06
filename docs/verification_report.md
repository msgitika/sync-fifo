# Verification Report: Synchronous FIFO

## 1. Scope

This report describes how the synchronous FIFO in `rtl/sync_fifo.v` was verified in simulation, what was checked, and what was not.

- **Design under test:** `sync_fifo` (parameters `DATA_WIDTH`, `DEPTH`)
- **Specification:** `docs/spec.md`
- **Verification level:** RTL simulation only (no gate-level simulation, no formal verification)

## 2. Environment

| Item | Version |
|---|---|
| Simulator | Icarus Verilog 14.0 (devel), run with `-g2012` |
| Waveform viewer | GTKWave 4.0.0-prealpha |
| Tool distribution | YosysHQ OSS CAD Suite (Windows x64) |

## 3. Verification architecture

| Component | File | Purpose |
|---|---|---|
| Testbench | `tb/tb_sync_fifo.v` | Clock, reset, stimulus tasks, directed tests, random tests, scoreboard, coverage counters |
| Assertion checker | `tb/fifo_assertions.sv` | Rules checked on every clock edge |

### 3.1 Scoreboard (reference model)

A SystemVerilog queue models the FIFO's contents. It is written from the specification and uses its own size, not the FIFO's internal state, to decide whether a write or read is accepted. On every rising clock edge:

1. The model decides whether a write and/or read is accepted, using the rules in the spec.
2. If a read is accepted, the oldest model entry is removed and compared with `rd_data`. This detects incorrect, missing, duplicated and misordered data.
3. If a write is accepted, `wr_data` is appended to the model.
4. Expected `overflow` and `underflow` values are computed for the next cycle.

On every falling clock edge, `count`, `empty`, `full`, `overflow` and `underflow` are compared with the model's predictions.

### 3.2 Stimulus

Inputs are driven on the falling clock edge by a `cycle(wr, rd, data)` task, so the DUT samples stable values at the following rising edge. The task can issue writes, reads and simultaneous writes and reads back to back.

## 4. Directed tests

| # | Scenario | What is checked |
|---|---|---|
| 1 | Reset behaviour | `count`, `empty` take their reset values on the first clock edge with `rst` high |
| 2 | Single write and read | `count` is 1, `empty` is 0, `rd_data` equals the written value; after the read, `count` is 0 and `empty` is 1 |
| 3 | Multiple writes | `DEPTH` writes are accepted and the scoreboard tracks them |
| 4 | FIFO full | `full` is 1 after `DEPTH` writes |
| 5 | FIFO empty | `empty` is 1 after draining `DEPTH` reads |
| 6 | Overflow | A write while full pulses `overflow` for one cycle, leaves `count` unchanged, and the dropped word never appears when the FIFO is drained |
| 7 | Underflow | A read while empty pulses `underflow` for one cycle |
| 8 | Simultaneous read and write | When empty (write accepted, read refused, `underflow` pulses), partially full (`count` unchanged), and full (both accepted, `full` remains, no `overflow`, `count` equals `DEPTH`) |
| 9 | Pointer rollover | Pointers moved to an offset position, then the FIFO is filled and drained so both pointers wrap |
| 10 | Repeated fill and drain | Three consecutive fill and drain rounds |
| 11 | Reset during operation | Reset with data stored clears `count` and makes the FIFO empty; reset asserted while `wr_en` is high leaves `count` at 0 |
| 12 | Different configurations | Same testbench run with `DEPTH` overridden to 12 (not a power of two) and 32 |

## 5. Constrained-random tests

1500 random cycles in three phases of 500. Each cycle randomises `wr_en`, `rd_en` and `wr_data`:

| Phase | Write probability | Read probability |
|---|---|---|
| Write-heavy | 80% | 20% |
| Read-heavy | 20% | 80% |
| Balanced | 50% | 50% |

The biased phases push the FIFO towards full and empty, where most corner cases occur. The scoreboard checks every cycle.

## 6. Assertions

Implemented as clocked immediate assertions, checked on every rising edge outside reset. (Icarus Verilog does not support concurrent `assert property`.)

| Assertion | Intent |
|---|---|
| `count <= DEPTH` | Occupancy bound |
| `!(full && empty)` | Flags are mutually exclusive |
| `full == (count == DEPTH)`, `empty == (count == 0)` | Flag correctness |
| `wr_ptr < DEPTH`, `rd_ptr < DEPTH` | Pointer bounds |
| `overflow == (prev write requested && prev full && prev no read)` | Overflow flag raised exactly when a write was refused |
| `underflow == (prev read requested && prev empty)` | Underflow flag raised exactly when a read was refused |
| `count == prev_count + accepted writes - accepted reads` | Count changes only through accepted operations (also checks that refused writes and reads leave the state unchanged) |
| After reset: count 0, empty 1, full 0, flags 0, pointers 0 | Reset behaviour |

Data ordering is checked by the scoreboard.

## 7. Functional coverage

Counters in the testbench record how many clock cycles each situation occurred, looking at the state before the edge. Results from one run of the complete test with the default configuration (16 x 8), directed and random tests combined:

| Situation | Cycles |
|---|---|
| FIFO full | 463 |
| FIFO empty | 401 |
| Write and read while full | 83 |
| Write and read while empty | 71 |
| Write while full (overflow attempt) | 286 |
| Read while empty (underflow attempt) | 303 |

All six situations were exercised. This is counter-based coverage and does not produce a coverage database or percentage.

## 8. Results

- All explicit directed-test checks reported PASS.
- No scoreboard FAIL messages and no assertion ERROR messages were produced for the default configuration (16 x 8) or for the depth 12 and depth 32 runs.
- A waveform of the fill, overflow and drain sequence is in `waveforms/fill_overflow.png`.

## 9. Evidence that the checks can fail

A checker that cannot fail proves nothing, so faults were injected deliberately. Changing the `empty` flag definition in the RTL from `count == 0` to `count == 1` produced FAIL messages on the `empty` checks (after a write, and after the following read), while the unaffected `count` and `rd_data` checks still passed. The RTL was then restored.

## 10. Limitations

- Verification is at RTL level. The synthesised netlists were not re-simulated against the RTL.
- Coverage is counter-based; there is no functional coverage database.
- Concurrent SVA is not used (tool limitation).
- Not every combination of width and depth was simulated: tested were 16 x 8 (default), depth 12 and depth 32. The directed tests assume at least four words, so very small depths are untested.
- Random stimulus uses the simulator's default random seed, so each run repeats the same sequence; other seeds were not explored.
- The testbench does not check `rd_data` while the FIFO is empty (it is not meaningful then).
