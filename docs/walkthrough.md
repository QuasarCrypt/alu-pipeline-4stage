# Walkthrough

## 1. Capture

The first stage saves the opcode and both 32-bit operands when **in_valid** is high. The input bus is free to change after the edge. Another operation can arrive on the next edge. Those requests are independent; this module does not contain a register file or resolve CPU data hazards.

## 2. Prepare

The second stage decides whether the operation uses the adder. For subtraction it flips every bit of B and sets the carry-in to 1, since A − B equals A + ~B + 1 in two's-complement arithmetic. For shifts it keeps B's bottom five bits, which represent 0 through 31. The ordinary unmodified B still goes down the logic path.

## 3. Execute

The third stage registers the 33-bit sum and the logic result. The extra sum bit is needed for unsigned carry. For subtraction the same bit means **no borrow**, so 0 − 1 gives result FFFFFFFF and carry 0. For signed overflow the sign test compares A with the effective B (inverted for subtraction), then checks whether the result changed sign relative to A. This differs from unsigned carry: 7FFFFFFF + 1 has signed overflow but no unsigned carry.

Right shifts show why the opcode matters: 80000000 shifted right by 31 is 00000001 with zero fill, or FFFFFFFF with sign fill. In the RTL, the signed cast makes the arithmetic shift fill with the sign bit.

## 4. Select and register the output

The final stage picks either the low 32 sum bits or the logic result. It also writes zero, negative, carry, and overflow on this same edge. Carry and overflow are gated by arithmetic mode, so a shift cannot accidentally inherit an arithmetic flag from an earlier request.

The valid bits advance every cycle. Payload registers update only on their matching valid bit. Here is a short trace; a dot means empty. Entries are the state **after** each rising edge.

| Edge | Stage 1 | Stage 2 | Stage 3 | Stage 4 (output) |
| --- | --- | --- | --- | --- |
| N | A | . | . | . |
| N+1 | B | A | . | . |
| N+2 | . | B | A | . |
| N+3 | C | . | B | A |
| N+4 | . | C | . | B |
| N+5 | . | . | C | . |
| N+6 | . | . | . | C |

The gap reaches the output at N+5. It does not change the latency of C. During reset, the valid bits all clear together, so no in-flight request can emerge later.

## 5. Verification

The reference computes subtraction directly and tests no-borrow with an unsigned comparison. It detects signed overflow using a wider exact result and a range check. These are different checks from the RTL's adder and sign formula. The scoreboard compares each expected slot after the edge, so a numerically correct result with the wrong valid timing still fails.

In GTKWave, add **clk**, **rst**, **in_valid**, **out_valid**, **v1**, **v2**, **v3**, **result**, **carry**, and **overflow**. Look at the first two inputs: FFFFFFFF + 1 returns zero with carry, then 7FFFFFFF + 1 returns 80000000 with overflow. Count the four rising edges from capture through output, including the capture edge.
