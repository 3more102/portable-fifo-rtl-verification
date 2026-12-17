`timescale 1ns/1ps

// Single-clock FIFO with ready/valid flow control.
// No fall-through: data becomes visible after the accepting clock edge.
module sync_fifo #(
    parameter int WIDTH = 8,
    parameter int DEPTH = 3
) (
    input  logic             clk,
    input  logic             rst_n,
    input  logic             in_valid,
    output logic             in_ready,
    input  logic [WIDTH-1:0] in_data,
    output logic             out_valid,
    input  logic             out_ready,
    output logic [WIDTH-1:0] out_data
);
    // Illegal parameters can produce legal-looking reversed ranges in
    // SystemVerilog. Diagnose them instead of simulating a nonfunctional FIFO.
    generate
        if (WIDTH <= 0) begin : invalid_width
            initial $fatal(1, "sync_fifo: WIDTH must be positive (got %0d)", WIDTH);
        end
        if (DEPTH <= 0) begin : invalid_depth
            initial $fatal(1, "sync_fifo: DEPTH must be positive (got %0d)", DEPTH);
        end
    endgenerate

    localparam int PTR_W = DEPTH > 1 ? $clog2(DEPTH) : 1;
    localparam int COUNT_W = DEPTH > 1 ? $clog2(DEPTH + 1) : 1;
    localparam logic [PTR_W-1:0] LAST_ADDR = PTR_W'(DEPTH - 1);
    localparam logic [COUNT_W-1:0] FULL_COUNT = COUNT_W'(DEPTH);

    logic [WIDTH-1:0] storage [0:DEPTH-1];
    logic [PTR_W-1:0] write_ptr, read_ptr;
    logic [COUNT_W-1:0] count;
    logic push, pop;

    assign out_valid = rst_n && (count != '0);
    assign out_data = storage[read_ptr];
    assign in_ready = rst_n && ((count != FULL_COUNT) || pop);
    assign pop = out_valid && out_ready;
    assign push = in_valid && in_ready;

    function automatic logic [PTR_W-1:0] increment(input logic [PTR_W-1:0] ptr);
        increment = ptr == LAST_ADDR ? '0 : ptr + 1'b1;
    endfunction

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            read_ptr <= '0;
            write_ptr <= '0;
            count <= '0;
        end else begin
            if (push) begin
                storage[write_ptr] <= in_data;
                write_ptr <= increment(write_ptr);
            end
            if (pop) begin
                read_ptr <= increment(read_ptr);
            end
            case ({push, pop})
                2'b10: count <= count + 1'b1;
                2'b01: count <= count - 1'b1;
                default: ;
            endcase
        end
    end
endmodule
