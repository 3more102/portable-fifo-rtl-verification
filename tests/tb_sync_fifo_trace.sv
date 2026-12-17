`timescale 1ns/1ps

// Exhaust every length-seven sequence over idle, push, pop, both, and reset.
// If a producer is blocked, it keeps its data and valid until transfer or reset.
module tb_sync_fifo_trace;
    parameter int DEPTH = 3;
    localparam int WIDTH = 16;
    localparam int STEPS = 7;
    localparam int TRACES = 5 ** STEPS;
    logic clk = 0;
    logic rst_n = 0;
    logic in_valid = 0;
    logic in_ready;
    logic [WIDTH-1:0] in_data = '0;
    logic out_valid;
    logic out_ready = 0;
    logic [WIDTH-1:0] out_data;
    sync_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (.*);

    logic [WIDTH-1:0] model [0:DEPTH-1];
    int used = 0;
    bit pending = 0;
    int full_replacements = 0;
    int stalled_heads = 0;
    int nonempty_resets = 0;
    int main_steps = 0;

    // Manual clock: inspect outputs after stimulus settles and again after
    // nonblocking state updates, without depending on scheduler race order.
    task automatic check_outputs;
        if (out_valid !== (rst_n && used > 0))
            $fatal(1, "depth %0d step %0d: out_valid, occupancy %0d", DEPTH, main_steps, used);
        if (in_ready !== (rst_n && (used < DEPTH || out_ready)))
            $fatal(1, "depth %0d step %0d: in_ready, occupancy %0d", DEPTH, main_steps, used);
        if (rst_n && used > 0 && out_data !== model[0])
            $fatal(1, "depth %0d step %0d: data %h != %h", DEPTH, main_steps, out_data, model[0]);
    endtask

    task automatic tick(input int op, input logic [WIDTH-1:0] data);
        bit take_in, take_out;
        rst_n = op != 4;
        if (!pending || !rst_n) in_data = data;
        in_valid = pending || op == 1 || op == 3 || op == 4;
        out_ready = op == 2 || op == 3 || op == 4;
        #2;
        check_outputs();
        if (!rst_n) begin
            if (used != 0) nonempty_resets++;
            used = 0;
            pending = 0;
        end else begin
            take_out = out_ready && used > 0;
            take_in = in_valid && (used < DEPTH || take_out);
            if (used == DEPTH && take_out && take_in) full_replacements++;
            if (used > 0 && !out_ready) stalled_heads++;
            pending = in_valid && !take_in;
            if (take_out) begin
                for (int i = 1; i < used; i++) model[i-1] = model[i];
                used--;
            end
            if (take_in) begin
                model[used] = in_data;
                used++;
            end
        end
        clk = 1;
        #2;
        check_outputs();
        clk = 0;
        #1;
    endtask

    initial begin
        for (int trace = 0; trace < TRACES; trace++) begin
            int sequence_code;
            tick(4, '0);
            sequence_code = trace;
            for (int i = 0; i < STEPS; i++) begin
                tick(sequence_code % 5, WIDTH'(trace * 11 + i));
                sequence_code /= 5;
                main_steps++;
            end
            while (used > 0 || pending) tick(2, '0);
            tick(2, '0); // No valid item may reappear after the drain.
        end
        if (full_replacements == 0 || stalled_heads == 0 || nonempty_resets == 0)
            $fatal(1, "depth %0d: missing an expected coverage bin", DEPTH);
        $display("PASS trace depth=%0d traces=%0d steps=%0d full_replace=%0d stall=%0d reset_nonempty=%0d",
                 DEPTH, TRACES, main_steps, full_replacements, stalled_heads, nonempty_resets);
        $finish;
    end
endmodule
