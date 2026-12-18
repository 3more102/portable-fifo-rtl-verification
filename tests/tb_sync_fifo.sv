`timescale 1ns/1ps

module tb_sync_fifo;
    parameter int DEPTH = 3;
    localparam int WIDTH = 16;
    logic clk = 0;
    logic rst_n = 0;
    logic in_valid = 0;
    logic in_ready;
    logic [WIDTH-1:0] in_data = '0;
    logic out_valid;
    logic out_ready = 0;
    logic [WIDTH-1:0] out_data;

    sync_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (.*);
    always #5 clk = ~clk;

    // A shifting reference queue rather than a copy of the ring-buffer logic.
    logic [WIDTH-1:0] queue [0:DEPTH-1];
    int used = 0;
    int pushed = 0, popped = 0, blocked = 0, replaced = 0;
    logic pop, push;
    logic [31:0] stimulus = 32'h39de54ac;

    task automatic step(input bit send, input bit accept, input logic [WIDTH-1:0] data);
        @(negedge clk);
        in_valid = send;
        in_data = data;
        out_ready = accept;
        @(posedge clk);
        if (out_valid !== (used > 0))
            $fatal(1, "DEPTH=%0d occupancy=%0d, wrong out_valid", DEPTH, used);
        if (in_ready !== ((used < DEPTH) || (used > 0 && accept)))
            $fatal(1, "DEPTH=%0d occupancy=%0d, wrong in_ready", DEPTH, used);
        if (used > 0 && out_data !== queue[0])
            $fatal(1, "DEPTH=%0d, got %h, expected %h", DEPTH, out_data, queue[0]);

        pop = accept && out_valid;
        push = send && in_ready;
        if (send && !in_ready) blocked++;
        if (push && pop && used == DEPTH) replaced++;
        if (pop) begin
            for (int i = 1; i < used; i++) queue[i - 1] = queue[i];
            used--;
            popped++;
        end
        if (push) begin
            queue[used] = data;
            used++;
            pushed++;
        end
    endtask

    initial begin
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        step(0, 1, '0); // Empty read attempt.
        for (int i = 0; i < DEPTH; i++) step(1, 0, WIDTH'(i + 1));
        step(1, 0, 'h1234); // Full and stalled: new data must be refused.
        step(1, 0, 'h1234); // A blocked producer holds valid and data.
        step(1, 1, 'h1234); // Full: pop and push on the same edge.
        for (int i = 0; i < DEPTH; i++) step(0, 1, '0);
        step(0, 1, '0); // Empty again.

        for (int i = 0; i < 600; i++) begin
            stimulus = (stimulus ^ (stimulus << 13));
            stimulus = (stimulus ^ (stimulus >> 17));
            stimulus = (stimulus ^ (stimulus << 5));
            // Hold pending transactions until acceptance in the random phase.
            if (in_valid && !push) step(1, stimulus[1], in_data);
            else step(stimulus[0], stimulus[1], stimulus[31:16]);
        end
        // Finish any pending transaction before draining the queue.
        if (in_valid && !push) step(1, 1, in_data);
        while (used > 0) step(0, 1, '0);
        if (pushed != popped || pushed <= DEPTH || blocked < 1 || replaced < 1)
            $fatal(1, "DEPTH=%0d, missing coverage or unbalanced transactions", DEPTH);

        $display("PASS DEPTH=%0d pushes=%0d pops=%0d blocked=%0d full_replacements=%0d",
                 DEPTH, pushed, popped, blocked, replaced);

        // A pulse wholly between rising edges still gates the interface,
        // but a synchronous reset must not change either pointer or count.
        for (int i = 0; i < DEPTH; i++) step(1, 0, WIDTH'('h6400 + i));
        @(negedge clk);
        in_valid = 1;
        in_data = 'hbad0;
        out_ready = 1;
        #1 rst_n = 0;
        #1;
        if (in_ready !== 1'b0 || out_valid !== 1'b0)
            $fatal(1, "DEPTH=%0d subcycle reset did not gate both handshakes", DEPTH);
        in_valid = 0;
        out_ready = 0;
        rst_n = 1;
        #1;
        if (in_ready !== 1'b0 || out_valid !== 1'b1 || out_data !== queue[0])
            $fatal(1, "DEPTH=%0d unclocked reset changed FIFO state", DEPTH);
        for (int i = 0; i < DEPTH; i++) step(0, 1, '0);
        step(0, 1, '0); // Retained words drain once, in order.

        // Reset flushes a queued item without exposing stale valid data.
        step(1, 0, 'hbeef);
        @(negedge clk);
        rst_n = 0;
        in_valid = 0;
        out_ready = 0;
        used = 0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1;
        step(0, 1, '0);
        $display("PASS DEPTH=%0d clocked flush and unclocked reset retention", DEPTH);
        $finish;
    end
endmodule
