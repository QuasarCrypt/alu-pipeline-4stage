`timescale 1ns/1ps

// A fixed-latency 32-bit ALU. There is no ready signal: every
// rising edge with in_valid high accepts one operation.
module alu_pipeline (
    input  wire        clk,
    input  wire        rst,
    input  wire        in_valid,
    input  wire [2:0]  op,
    input  wire [31:0] a,
    input  wire [31:0] b,
    output reg         out_valid,
    output reg  [31:0] result,
    output reg         zero,
    output reg         negative,
    output reg         carry,
    output reg         overflow
);
    localparam [2:0] ADD = 3'd0, SUB = 3'd1, OP_AND = 3'd2,
                     OP_OR = 3'd3, OP_XOR = 3'd4, SLL = 3'd5,
                     SRL = 3'd6, SRA = 3'd7;

    reg v1, v2, v3;

    // Stage 1 registers the external request.
    reg [2:0] op1;
    reg [31:0] a1, b1;

    // Stage 2 decodes the arithmetic mode and prepares the operands.
    reg [2:0] op2;
    reg [31:0] a2, b2, add_b2;
    reg [4:0] shift2;
    reg arith2, sub2;

    // Stage 3 registers the arithmetic and logic paths.
    reg [32:0] sum3;
    reg [31:0] logic3;
    reg arith3, overflow3;
    wire [32:0] sum2 = {1'b0, a2} + {1'b0, add_b2} + {32'b0, sub2};
    wire [31:0] selected3 = arith3 ? sum3[31:0] : logic3;

    always @(posedge clk) begin
        if (rst) begin
            v1        <= 1'b0;
            v2        <= 1'b0;
            v3        <= 1'b0;
            out_valid <= 1'b0;
            result    <= 32'b0;
            zero      <= 1'b0;
            negative  <= 1'b0;
            carry     <= 1'b0;
            overflow  <= 1'b0;
        end else begin
            // Valid bits move every cycle, including bubbles. Internal
            // payload registers are only read when their stage is valid.
            v1        <= in_valid;
            v2        <= v1;
            v3        <= v2;
            out_valid <= v3;

            if (in_valid) begin
                op1 <= op;
                a1  <= a;
                b1  <= b;
            end

            if (v1) begin
                op2    <= op1;
                a2     <= a1;
                b2     <= b1;
                arith2 <= (op1 == ADD || op1 == SUB);
                sub2   <= (op1 == SUB);
                // A - B = A + ~B + 1, including the extra carry bit.
                add_b2 <= (op1 == SUB) ? ~b1 : b1;
                shift2 <= b1[4:0];
            end

            if (v2) begin
                sum3      <= sum2;
                arith3    <= arith2;
                // For SUB, add_b2 uses the inverted sign of b.
                overflow3 <= (a2[31] == add_b2[31]) && (sum2[31] != a2[31]);
                case (op2)
                    OP_AND: logic3 <= a2 & b2;
                    OP_OR:  logic3 <= a2 | b2;
                    OP_XOR: logic3 <= a2 ^ b2;
                    SLL:    logic3 <= a2 << shift2;
                    SRL:    logic3 <= a2 >> shift2;
                    SRA:    logic3 <= $signed(a2) >>> shift2;
                    default: logic3 <= 32'b0;
                endcase
            end

            // Stage 4 selects a result and registers its flags on the same edge.
            if (v3) begin
                result   <= selected3;
                zero     <= (selected3 == 32'b0);
                negative <= selected3[31];
                carry    <= arith3 && sum3[32];
                overflow <= arith3 && overflow3;
            end
        end
    end
endmodule
