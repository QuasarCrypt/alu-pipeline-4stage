`timescale 1ns/1ps

module alu_pipeline_tb;
    reg clk = 0;
    always #5 clk = ~clk;

    reg rst = 1, in_valid = 0;
    reg [2:0] op = 0;
    reg [31:0] a = 0, b = 0;
    wire out_valid, zero, negative, carry, overflow;
    wire [31:0] result;

    alu_pipeline dut (
        .clk(clk), .rst(rst), .in_valid(in_valid), .op(op), .a(a), .b(b),
        .out_valid(out_valid), .result(result), .zero(zero),
        .negative(negative), .carry(carry), .overflow(overflow)
    );

    // Reference: arithmetic subtraction is direct, and signed overflow
    // is a range check on a sign-extended, 33-bit mathematical result.
    function [35:0] expected;
        input [2:0] fn;
        input [31:0] x, y;
        reg [31:0] z;
        reg [32:0] unsigned_sum;
        reg [63:0] sign_filled;
        reg signed [32:0] sx, sy, exact_value;
        reg c, ov;
        begin
            sx = {x[31], x};
            sy = {y[31], y};
            c = 0;
            ov = 0;
            case (fn)
                0: begin
                    unsigned_sum = {1'b0,x} + {1'b0,y};
                    z = unsigned_sum[31:0];
                    c = unsigned_sum[32];
                    exact_value = sx + sy;
                end
                1: begin
                    z = x - y;
                    c = (x >= y);
                    exact_value = sx - sy;
                end
                2: z = x & y;
                3: z = x | y;
                4: z = x ^ y;
                5: z = x << y[4:0];
                6: z = x >> y[4:0];
                7: begin
                    // Sign-extend by hand and shift the wider unsigned word.
                    sign_filled = {{32{x[31]}},x};
                    z = sign_filled >> y[4:0];
                end
                default: z = 32'bx;
            endcase
            if (fn < 2)
                ov = (exact_value > 33'sd2147483647) ||
                     (exact_value < -33'sd2147483648);
            expected = {z, (z == 0), z[31], c, ov};
        end
    endfunction

    reg [35:0] pipe [0:3];
    reg [3:0] valid_pipe = 0;
    reg [35:0] last_output = 0;
    integer cycle = 0, accepted = 0, checked = 0, flushed = 0;
    integer streak = 0, longest = 0, bubbles = 0;
    integer j;

    always @(posedge clk) begin
        cycle = cycle + 1;
        if (rst) begin
            for (j = 0; j < 4; j = j + 1)
                if (valid_pipe[j] && j != 3) flushed = flushed + 1;
            valid_pipe = 0;
            last_output = 0;
            streak = 0;
        end else begin
            for (j = 3; j > 0; j = j - 1) pipe[j] = pipe[j-1];
            valid_pipe = {valid_pipe[2:0], in_valid};
            pipe[0] = expected(op, a, b);
            if (in_valid) accepted = accepted + 1;
        end

        // Check after the DUT's nonblocking assignments have settled.
        #1;
        if (out_valid !== valid_pipe[3])
            $fatal(1, "Cycle %0d: out_valid=%b expected %b", cycle, out_valid, valid_pipe[3]);
        if (valid_pipe[3]) begin
            if ({result, zero, negative, carry, overflow} !== pipe[3])
                $fatal(1, "Cycle %0d: got %09h expected %09h",
                    cycle, {result, zero, negative, carry, overflow}, pipe[3]);
            last_output = pipe[3];
            checked = checked + 1;
            streak = streak + 1;
            if (streak > longest) longest = streak;
        end else begin
            if ({result, zero, negative, carry, overflow} !== last_output)
                $fatal(1, "Cycle %0d: payload changed without a valid result", cycle);
            streak = 0;
            if (!rst) bubbles = bubbles + 1;
        end
    end

    // Run one input slot. Calls start and end on falling edges.
    task step;
        input en;
        input [2:0] fn;
        input [31:0] x, y;
        begin
            in_valid = en;
            op = fn;
            a = x;
            b = y;
            @(negedge clk);
        end
    endtask

    function [31:0] next_seed;
        input [31:0] seed;
        reg [31:0] t;
        begin
            t = seed ^ (seed << 13);
            t = t ^ (t >> 17);
            next_seed = t ^ (t << 5);
        end
    endfunction

    integer i;
    reg [31:0] rng = 32'h158CEB21;
    reg [31:0] ra;
    initial begin
        #50000;
        $fatal(1, "Simulation timed out");
    end

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/alu.vcd");
            $dumpvars(0, alu_pipeline_tb);
        end
        repeat (2) @(negedge clk);
        rst = 0;

        step(1, 0, 32'hFFFFFFFF, 1);
        step(1, 0, 32'h7FFFFFFF, 1);
        step(1, 0, 32'h80000000, 32'h80000000);
        step(1, 0, 0, 0);
        step(1, 1, 0, 1);
        step(1, 1, 7, 7);
        step(1, 1, 32'h80000000, 1);
        step(1, 1, 32'h7FFFFFFF, 32'hFFFFFFFF);
        step(1, 1, 0, 32'h80000000);
        step(1, 1, 32'h80000000, 32'h80000000);
        step(1, 2, 32'hF0F0F0F0, 32'h0F0F0F0F);
        step(1, 3, 32'hF0F0F0F0, 32'h0F0F0F0F);
        step(1, 4, 32'hAAAAAAAA, 32'hAAAAAAAA);
        step(1, 5, 1, 31);
        step(1, 6, 32'h80000000, 31);
        step(1, 7, 32'h80000000, 31);
        step(1, 7, 32'h80000000, 32);
        step(1, 5, 1, 63);
        repeat (4) step(0, 0, 0, 0);
        if (checked != 18) $fatal(1, "Directed count %0d", checked);
        $display("PASS directed: 18/18 edge and flag cases");

        for (i = 0; i < 1024; i = i + 1) begin
            rng = next_seed(rng); ra = rng;
            rng = next_seed(rng);
            step(1, i[2:0], ra, rng);
        end
        repeat (4) step(0, 0, 0, 0);
        if (checked != 1042 || longest != 1024)
            $fatal(1, "Continuous flow: checked=%0d longest=%0d", checked, longest);
        $display("PASS continuous: 1024/1024 results, 1024 consecutive valid cycles");

        for (i = 0; i < 128; i = i + 1) begin
            rng = next_seed(rng); ra = rng;
            rng = next_seed(rng);
            step(i[1:0] != 2'd1, i[4:2], ra, rng);
        end
        repeat (4) step(0, 0, 0, 0);
        if (checked != 1138) $fatal(1, "Bubble test count %0d", checked);
        $display("PASS bubbles: 96/96 results, 32 empty input slots, cycle alignment checked");

        step(1, 0, 123, 9);
        step(1, 1, 9, 123);
        step(1, 4, 9, 123);
        rst = 1;
        step(0, 0, 0, 0);
        rst = 0;
        step(1, 7, 32'hF0000000, 4);
        repeat (5) step(0, 0, 0, 0);
        if (checked != 1139 || accepted != 1142 || flushed != 3)
            $fatal(1, "Reset counts %0d accepted, %0d checked, %0d flushed",
                accepted, checked, flushed);
        $display("PASS reset: 3 pending operations flushed, next operation passed");
        $display("ALL CHECKS PASSED: %0d outputs checked, %0d idle output cycles checked",
                 checked, bubbles);
        $finish;
    end
endmodule
