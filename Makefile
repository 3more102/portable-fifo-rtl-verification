IVERILOG ?= iverilog
VVP ?= vvp

.PHONY: test test-params test-traces clean

test: build/fifo-1 build/fifo-3 build/fifo-4 test-params
	@set -e; for depth in 1 3 4; do $(VVP) build/fifo-$$depth; done

build/fifo-%: rtl/sync_fifo.sv tests/tb_sync_fifo.sv
	@mkdir -p build
	$(IVERILOG) -g2012 -Wall -s tb_sync_fifo -P tb_sync_fifo.DEPTH=$* -o $@ $^

test-params:
	IVERILOG="$(IVERILOG)" VVP="$(VVP)" bash tests/test_params.sh

TRACE_DEPTHS := 1 2 3 4 5
test-traces: $(addprefix build/trace-,$(TRACE_DEPTHS))
	@set -e; for depth in $(TRACE_DEPTHS); do $(VVP) build/trace-$$depth; done

build/trace-%: rtl/sync_fifo.sv tests/tb_sync_fifo_trace.sv
	@mkdir -p build
	$(IVERILOG) -g2012 -Wall -s tb_sync_fifo_trace -P tb_sync_fifo_trace.DEPTH=$* -o $@ $^

clean:
	rm -rf build
