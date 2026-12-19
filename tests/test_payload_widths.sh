#!/bin/sh
# Run from the repository root with Icarus Verilog on PATH.
set -eu
build_dir="${BUILD_DIR:-build/payload}"
mkdir -p "$build_dir"
for width in 1 17 33 65; do
    for depth in 1 3; do
        output="$build_dir/width-$width-depth-$depth"
        "${IVERILOG:-iverilog}" -g2012 -Wall -s tb_sync_fifo_payload \
            -P "tb_sync_fifo_payload.WIDTH=$width" \
            -P "tb_sync_fifo_payload.DEPTH=$depth" -o "$output" \
            "${FIFO_RTL:-rtl/sync_fifo.sv}" tests/tb_sync_fifo_payload.sv
        "${VVP:-vvp}" "$output"
    done
done
