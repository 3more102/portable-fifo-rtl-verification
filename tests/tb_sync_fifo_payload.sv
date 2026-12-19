`timescale 1ns/1ps

// Check each lane without relying on host-sized integer random payloads.
module tb_sync_fifo_payload;
    parameter int WIDTH = 65;
    parameter int DEPTH = 3;
    logic clk = 0;
    logic rst_n = 0;
    logic in_valid = 0;
    logic in_ready;
    logic [WIDTH-1:0] in_data = '0;
    logic out_valid;
    logic out_ready = 0;
    logic [WIDTH-1:0] out_data;
    logic [WIDTH-1:0] expected [0:DEPTH-1];
    int used = 0;
    int transfers = 0;
    int replaced = 0;
    int stalls = 0;
    sync_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (.*);

    task automatic tick(input logic send, input logic accept,
                        input logic [WIDTH-1:0] word);
        logic pop, push;
        in_valid = send;
        out_ready = accept;
        in_data = word;
        #2;
        pop = accept && used != 0;
        push = send && (used < DEPTH || pop);
        if (out_valid !== (used != 0) || in_ready !== (used < DEPTH || pop))
            $fatal(1, "WIDTH=%0d DEPTH=%0d occupancy=%0d handshake mismatch", WIDTH, DEPTH, used);
        if (used != 0 && out_data !== expected[0])
            $fatal(1, "WIDTH=%0d DEPTH=%0d got=%h expected=%h payload mismatch",
                   WIDTH, DEPTH, out_data, expected[0]);
        if (used == DEPTH && pop && push)
            replaced++;
        if (send && !push)
            stalls++;
        if (pop) begin
            for (int i = 1; i < used; i++)
                expected[i - 1] = expected[i];
            used--;
            transfers++;
        end
        if (push) begin
            expected[used] = word;
            used++;
        end
        clk = 1;
        #2;
        clk = 0;
    endtask

    initial begin
        logic [WIDTH-1:0] hot;
        #2;
        clk = 1;
        #2;
        clk = 0;
        rst_n = 1;
        for (int bit_index = 0; bit_index < WIDTH; bit_index++) begin
            hot = '0;
            hot[bit_index] = 1'b1;
            for (int i = 0; i < DEPTH; i++)
                tick(1, 0, i % 2 ? ~hot : hot);
            // A pending producer presents the exact same full-width word
            // on a stalled edge and the following full replacement edge.
            tick(1, 0, ~hot);
            tick(1, 1, ~hot);
            for (int i = 0; i < DEPTH; i++)
                tick(0, 1, '0);
            tick(0, 1, '0);
        end
        if (used != 0 || transfers != WIDTH * (DEPTH + 1) ||
            replaced != WIDTH || stalls != WIDTH)
            $fatal(1, "Missing directed wide-payload coverage");
        $display("PASS payload width=%0d depth=%0d transfers=%0d full_replacements=%0d stalls=%0d",
                 WIDTH, DEPTH, transfers, replaced, stalls);
        $finish;
    end
endmodule
