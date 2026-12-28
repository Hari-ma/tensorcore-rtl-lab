# Microarchitecture and interface specification

## Operation

For a tile with T rows and columns and an inner dimension K, input beat k carries A[0:T-1,k] in in_a and B[k,0:T-1] in in_b. Signed lane 0 occupies the least-significant DATA_W bits. The result is C[r,c] = sum over k of A[r,k] * B[k,c], using two's-complement modular ACC_W arithmetic. For instance, A=[[1,2],[3,4]] and B=[[5,6],[7,8]] are transmitted as A columns [1,3],[2,4] and B rows [5,6],[7,8]; output [19,22,43,50].

TILE and widths are positive compile-time parameters; use IDX_W at its default computed value. With ACC_W smaller than the product width, the signed product is truncated to ACC_W; otherwise it is sign extended. No saturation is provided. For default INT8 and K<=255, even the worst-case absolute sum is comfortably inside signed INT32.

## Interface contract

| Group | Signals | Rule |
|---|---|---|
| Clock/reset | clk, rst_n | All transfers on rising edges; rst_n=0 synchronously clears state |
| Command | cmd_valid, cmd_ready, cmd_k | One outstanding tile; command accepted only in IDLE |
| Input | in_valid, in_ready, in_a, in_b | One A-column/B-row pair per handshake; hold valid and payload until accepted |
| Output | out_valid, out_ready, out_row, out_col, out_data, out_last | Payload stable until accepted; last high only on final element |
| Completion | done | One cycle high following last output handshake |
| Debug | active_cycles, input_wait_cycles, output_wait_cycles | Unsigned 32-bit counters reset by new command; accumulate during operation |

Reset aborts outstanding work without emitting a completion. K=0 clears accumulators and immediately enters output drain. Inputs are accepted only until exactly K beats; outputs begin only after the final product is accumulated. No interleaving of two tiles and no simultaneous command/input handshake are supported.

## State and pipeline

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> COMPUTE: cmd accepted, K > 0
    IDLE --> DRAIN: cmd accepted, K = 0
    COMPUTE --> COMPUTE: accept and/or retire
    COMPUTE --> DRAIN: final product retired
    DRAIN --> DRAIN: not final accepted result
    DRAIN --> IDLE: final output accepted
```

The product registers update only on input handshakes. The corresponding valid bit shifts every clock; the accumulators update only on valid products. The accepted and retired counters prevent over-acceptance and premature drain. Since accumulation has no downstream stall during compute, one valid product per clock can retire safely; input bubbles simply clear the product-valid bit. In DRAIN the accumulation registers are no longer written, keeping the row-major output mux stable even under backpressure.

### Example: TILE=2, K=2, no stalls

| Rising edge relative to command | Input | Product retirement | Output |
|---:|---|---|---|
| 0 | Command accepted | — | — |
| 1 | k=0 accepted | — | — |
| 2 | k=1 accepted | k=0 | — |
| 3 | — | k=1 (transition to DRAIN) | — |
| 4 | — | — | C[0,0] |
| 5 | — | — | C[0,1] |
| 6 | — | — | C[1,0] |
| 7 | — | — | C[1,1], last |

The active-cycle counter is 7 at completion in this example. K=0 has T² active cycles. For K>0, no-stall active cycles = K+1+T². While waiting for input (ready high but valid low), input_wait increments; while waiting for the consumer (valid high but ready low), output_wait increments. Exact measured latency = no-stall active cycles + both counters.

## Trade-offs and implementation limits

- A tiled outer product reuses each A and B operand across T parallel PEs. Multiplier count and accumulator storage scale quadratically in T.
- Broadcast input fanout and output mux depth increase with tile dimension. Register duplication and tiled hierarchy could help routing and timing.
- Serial output reduces interface width but limits end-to-end utilization for small K.
- Multiplication is pipelined from accumulation, but exact Fmax requires technology-specific synthesis, constraints and timing analysis.
- The generic synthesis target reports logic cells without implying foundry gate area or power.
- Counters wrap naturally after 2^32 increments. The transaction counters have enough width to count exactly K in the supported range.
