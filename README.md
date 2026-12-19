# Portable FIFO: RTL and verification

A small, parameterized **single-clock** SystemVerilog FIFO and an independent,
self-checking testbench. The RTL uses a ring buffer; the testbench uses a
shifting reference queue and checks ready, valid, and ordered data every cycle.

## Interface contract

- An input transfers when `in_valid && in_ready` is true at the active clock edge.
- An output transfers when `out_valid && out_ready` is true at that edge.
- A full FIFO accepts a new item on the edge that removes the oldest one.
- An empty FIFO has no direct input-to-output bypass. `out_data` is meaningful
  only when `out_valid` is high.
- Hold a pending input stable while `in_ready` is low. When the consumer stalls,
  the FIFO holds its valid output until accepted.
- Active-low synchronous reset discards pending items. Reset masks the two
  handshake outputs. Parameters `WIDTH` and `DEPTH` must be positive.

## Run locally

Requires GNU Make and Icarus Verilog (`iverilog` and `vvp`) on `PATH`.
Verified locally with Icarus Verilog 12.0.

```sh
make test
```

This compiles and runs the same testbench with depths 1, 3 and 4. To run only
the non-power-of-two configuration without Make:

```sh
mkdir -p build
iverilog -g2012 -Wall -s tb_sync_fifo -P tb_sync_fifo.DEPTH=3 \
  -o build/fifo-3 rtl/sync_fifo.sv tests/tb_sync_fifo.sv
vvp build/fifo-3
```

Each configuration tests an empty read attempt, full/backpressure behavior,
full simultaneous enqueue/dequeue, repeated pointer wrap, and a reset that
flushes a queued item. Directed cases are followed by 600 cycles of seeded
pseudorandom traffic and a complete drain. A mismatch stops the run with
`$fatal`. Positive runs print two PASS lines per depth.

## Observed results

| Depth | Enqueues | Dequeues | Blocked input cycles | Full pop + push |
| --- | ---: | ---: | ---: | ---: |
| 1 | 236 | 236 | 162 | 168 |
| 3 | 274 | 274 | 100 | 85 |
| 4 | 285 | 285 | 78 | 68 |

These counts are from the balanced run before the separate reset-flush case.
These are behavioral simulation results, not formal proof, FPGA synthesis,
timing closure, or validation for crossing clock domains.

## Exhaustive short control traces

`make test-traces` independently checks 78,125 seven-step traces at each depth
1–5 (2,734,375 enumerated steps total, excluding reset setup and final drains).
Each step chooses idle, send, receive, both, or reset. A blocked producer holds
its input until acceptance or reset. An independent shifting queue checks both
handshake signals and the valid output word before and after the clock edge.
Each trace starts from reset, then drains and verifies the FIFO is empty.

The suite detects locally injected failures that (1) refuse replacements on a
full FIFO and (2) remove reset masking from output valid. Exhaustiveness
applies only to this bounded control alphabet, one deterministic payload
pattern, and the five simulated depths. It is not a formal proof.

## Full-width payload coverage

Run `sh tests/test_payload_widths.sh` to check widths 1, 17, 33 and 65 at
depths 1 and 3. Walking one and walking zero patterns verify each lane
independently during full stalls, full replacements and complete drains.
This separates payload-width coverage from the fixed-width trace suite.
It catches a deliberately truncated (16-bit) datapath that the 16-bit
suite cannot observe. This is behavioral simulation only.
