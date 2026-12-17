#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

check() {
    local width=$1 depth=$2 diagnostic=${3:-}
    "${IVERILOG:-iverilog}" -g2012 -Wall -s tb_sync_fifo_params \
        -P "tb_sync_fifo_params.WIDTH=$width" -P "tb_sync_fifo_params.DEPTH=$depth" \
        -o "$tmp/params" rtl/sync_fifo.sv tests/tb_sync_fifo_params.sv
    if [[ -z $diagnostic ]]; then
        "${VVP:-vvp}" "$tmp/params"
    elif "${VVP:-vvp}" "$tmp/params" > "$tmp/result" 2>&1; then
        cat "$tmp/result"
        printf 'FAIL: WIDTH=%s DEPTH=%s should be rejected\n' "$width" "$depth" >&2
        return 1
    elif ! grep -Fq -- "$diagnostic" "$tmp/result"; then
        cat "$tmp/result"
        printf 'FAIL: expected diagnostic: %s\n' "$diagnostic" >&2
        return 1
    else
        printf 'PASS WIDTH=%s DEPTH=%s rejected with the expected diagnostic\n' "$width" "$depth"
    fi
}

check 0 3 'sync_fifo: WIDTH must be positive (got 0)'
check -1 3 'sync_fifo: WIDTH must be positive (got -1)'
check 8 0 'sync_fifo: DEPTH must be positive (got 0)'
check 8 -1 'sync_fifo: DEPTH must be positive (got -1)'
check 1 1
check 1 3
check 33 5
