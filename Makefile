IVERILOG ?= iverilog
VVP ?= vvp

.PHONY: test clean

test: build/fifo-1 build/fifo-3 build/fifo-4
	@set -e; for depth in 1 3 4; do $(VVP) build/fifo-$$depth; done

build/fifo-%: rtl/sync_fifo.sv tests/tb_sync_fifo.sv
	@mkdir -p build
	$(IVERILOG) -g2012 -Wall -s tb_sync_fifo -P tb_sync_fifo.DEPTH=$* -o $@ $^

clean:
	rm -rf build
