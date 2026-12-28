# Interview preparation

Use this as a study guide, not a claim of independent work. Reproduce the project, inspect waveforms, explain decisions and document your own improvements.

1. **Why a tiled outer-product architecture?** Each input row/column pair is broadcast; T inputs on each side generate T² MACs, increasing operand reuse.
2. **Why ready/valid?** A transfer occurs only when both are high. The producer must keep valid data stable until a transfer; the consumer can stall.
3. **Why two K counters?** Accepted products and retired products differ by the pipeline depth. Switching to output on final acceptance would miss the last product.
4. **Why register the products?** It splits multiplier and accumulator critical paths. Actual timing benefit depends on synthesis and placement.
5. **How does the design handle overflow?** Signed arithmetic is explicitly sign-extended or truncated, and accumulator values wrap modulo 2^ACC_W. A deliberately narrow accumulator regression exercises wrap.
6. **How is the design verified?** A Python integer model computes the expected tile independently; the SV testbench checks every element, indices, last flag, stalled payload, reset and cycle counters.
7. **What is the throughput/latency difference?** Peak 16 MAC/cycle on a 4×4 tile, while active latency includes final pipeline retirement and serial output drain.
8. **What does Yosys show?** Generic logic structure and cell counts; not physical PPA, routing or validated maximum frequency.
9. **How would you improve it?** Add ping-pong accumulation buffers for overlapped tiles, multi-bank output, configurable mixed precision, sparsity gating and formal protocol properties.
10. **What about memory?** The top-level assumes input operands arrive as streams. A real system needs tiling at memory level, buffering, scheduling and a bus interface.

## Candidate portfolio wording

After personally reproducing and studying the work:

- Implemented and evaluated an educational SystemVerilog streaming INT8 GEMM tile with a signed pipelined 4×4 MAC datapath and ready/valid flow control.
- Built a Python bit-exact golden model and self-checking SystemVerilog regression covering directed/random arithmetic, backpressure, reset and parameter variation; automated simulation and generic synthesis with GitHub Actions.

Only include verified CI outcomes and measured synthesis values from the actual logs. Do not imply employment by, endorsement from, or access to proprietary NVIDIA designs.
