`timescale 1ns/1ps

// A passing invalid configuration is a bug. The runner requires an immediate
// DUT diagnostic rather than mistaking a compilation failure or timeout for it.
module tb_sync_fifo_params #(
    parameter integer WIDTH = 1,
    parameter integer DEPTH = 1
);
    reg clk = 0;
    always #5 clk = !clk;
    reg rst_n = 0, in_valid = 0, out_ready = 0;
    reg [WIDTH-1:0] in_data = '0;
    wire in_ready, out_valid;
    wire [WIDTH-1:0] out_data;

    sync_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (.*);

    initial begin
        if (WIDTH <= 0 || DEPTH <= 0) begin
            #1;
            $display("FAIL: invalid parameters reached simulation time 1 ns");
            $finish;
        end
        @(negedge clk);
        rst_n = 1;
        in_valid = 1;
        in_data = '0;
        in_data[WIDTH-1] = 1'b1;
        #1;
        if (in_ready !== 1'b1 || out_valid !== 1'b0)
            $fatal(1, "Empty FIFO handshake is incorrect");
        @(negedge clk);
        in_valid = 0;
        out_ready = 1;
        #1;
        if (out_valid !== 1'b1 || out_data !== in_data)
            $fatal(1, "Accepted flit did not preserve the most significant bit");
        @(negedge clk);
        #1;
        if (out_valid !== 1'b0)
            $fatal(1, "Output not empty after a single pop");
        $display("PASS WIDTH=%0d DEPTH=%0d", WIDTH, DEPTH);
        $finish;
    end
endmodule
