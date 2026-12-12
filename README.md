# Four-Stage 32-bit ALU

A standalone Verilog arithmetic logic unit that accepts independent operations on consecutive clocks. The project shows how to keep results, flags, and valid bits aligned through a pipeline with empty input slots.

## Data flow

    op, a, b -> [1: Capture] -> [2: Prepare] -> [3: Execute] -> [4: Write result]
    in_valid ->      v1      ->      v2     ->      v3      ->     out_valid

All stages register on the rising edge. If an input is accepted at edge N, the result appears just after edge N+3: the capture edge is the first of four stage edges. Once the pipeline is full, it can return one result per clock. This is a cycle-level property; no maximum clock frequency was measured.

## Interface

Drive **in_valid** high for each operation to accept. There is no backpressure: the consumer needs to read every result for which **out_valid** is high. A low **in_valid** inserts an empty slot; requests already in flight keep advancing on schedule. Output data and flags hold their last values during empty output slots. Active-high synchronous **rst** discards pending operations and clears the outputs at the rising edge.

| op | Operation | Result |
| --- | --- | --- |
| 0 | ADD | a + b, low 32 bits |
| 1 | SUB | a − b, low 32 bits |
| 2 | AND | a & b |
| 3 | OR | a OR b |
| 4 | XOR | a XOR b |
| 5 | SLL | a shifted left by b[4:0] |
| 6 | SRL | a shifted right with zero fill by b[4:0] |
| 7 | SRA | a shifted right with sign fill by b[4:0] |

**zero** marks a zero result; **negative** copies bit 31. For ADD, **carry** is the unsigned carry out. For SUB, **carry** is 1 when no unsigned borrow is needed, and 0 when a borrow is needed. **overflow** marks a signed result outside the 32-bit two's-complement range. Carry and overflow are zero for logic and shift operations.

The design uses one 33-bit arithmetic expression for ADD and SUB and a separate logic path. The fourth stage selects the output and registers its flags together. Only valid bits and external outputs reset; invalid internal payload is ignored. This keeps the reset behavior easy to follow without resetting every data register.

## Run

Requires Make and Icarus Verilog (iverilog and vvp). GTKWave is optional.

```sh
make test
make build/alu.vcd
gtkwave build/alu.vcd   # Or use: make wave
```

The testbench uses a reference model and checks the exact output edge, data, and all flags. It exits with an error on any mismatch. The compile command uses SystemVerilog mode for testbench features such as **$fatal**; the DUT uses Verilog constructs.

## Verified results

Icarus Verilog 12.0 on Linux:

| Check | Result |
| --- | --- |
| Directed edge and flag cases | 18/18 |
| Deterministic varied inputs, rotating through every opcode | 1,024/1,024 results in 1,024 consecutive valid cycles |
| Mixed traffic with empty input slots | 96/96 results in the correct slots; 32 inserted empty slots |
| Reset with operations in flight | 3 discarded; first post-reset result passed |
| Total comparisons | 1,139 valid outputs and 52 idle output cycles checked |

Two throwaway mutations also failed as expected: advancing **out_valid** by one stage and inverting the subtraction carry bit. These are RTL simulation results. No FPGA build, physical test, or frequency estimate is included.

## Next improvements

Add buffering or ready/valid flow control if a consumer cannot take each output immediately. Synthesize for a chosen device and measure timing before claiming a clock speed. Compare with a single-stage implementation at the same constraints to see whether these particular register boundaries help.

See the [block-by-block walkthrough](docs/walkthrough.md) for details.

## License

The original RTL, testbench, and documentation in this repository are licensed under the [Apache License 2.0](LICENSE).
