# Tensor Tile RTL Lab

[![RTL verification and synthesis](https://github.com/Hari-ma/tensorcore-rtl-lab/actions/workflows/rtl-ci.yml/badge.svg)](https://github.com/Hari-ma/tensorcore-rtl-lab/actions/runs/52369547714)

**A streaming, parameterizable INT8 matrix-multiply accelerator with cycle-level verification and generic synthesis.**

An original educational GPU/AI hardware portfolio project for digital design, RTL verification and computer architecture interviews. It models a tiled multiply-accumulate engine, not any proprietary NVIDIA GPU implementation.

## Architecture

```mermaid
flowchart LR
    A["A[:,k] · packed signed INT8"] --> M
    B["B[k,:] · packed signed INT8"] --> M
    C["Command · K"] --> F["Controller"]
    F --> M["4×4 PE array · 16 signed multipliers"]
    M --> P["Registered products"]
    P --> S["16 signed INT32 accumulators"]
    S --> O["Row-major output mux · ready/valid"]
    F --> O
    F --> T["Cycle & stall counters"]
```

For each accepted input beat, broadcast an A column and B row to form one outer product. Each processing element computes `acc[r,c] += A[r,k] * B[k,c]`. The multiplier and accumulator stages operate concurrently on successive beats. After the last registered product retires, the controller streams the result tile, one element per accepted output beat.

| Design property | Default |
|---|---|
| Tile shape | 4 × 4 |
| Signed operand width | 8 bits |
| Signed accumulator | 32 bits, modular wrap |
| Maximum K | 255 |
| Datapath | Registered multiply + accumulation |
| Compute input rate | One outer product/cycle |
| Peak compute | 16 MACs/cycle |
| Results | Row-major, ready/valid, backpressure |
| Clock and reset | Single clock, synchronous active-low reset |

## Quick start

Linux / WSL / GitHub Actions:

```bash
sudo apt-get update
sudo apt-get install -y iverilog verilator yosys make python3
make model           # independent Python model unit tests
make lint            # RTL lint
make regression      # four configurations; self-checking SystemVerilog simulation
make synth           # generic logic synthesis and netlist
python3 scripts/compare_throughput.py
```

For a phone-only workflow: open this repository's **Actions** tab, select **RTL verification and synthesis**, select **Run workflow** if enabled, and download the `rtl-verification-evidence` artifact once completed. It contains simulator logs, VCD waveforms, tool versions, synthesis report and generic netlist. For local waveform inspection, use GTKWave: `gtkwave build/t4_d8_a32_k8/wave.vcd`.

### Verification plan

A seeded, bit-exact Python reference writes signed input and expected result vectors. The SystemVerilog driver checks every output coordinate, signed value, and last marker against the golden model. It also independently counts cycles and stalls, checks held output stability, and aborts on a timeout.

| Coverage target | Implemented test |
|---|---|
| Signed multiply | Positive, negative, zero, -128 and +127 extremes (INT8) |
| Empty inner dimension | K=0, zero tile without input |
| Maximum inner dimension | K=255; uninterrupted benchmark |
| Randomized arithmetic | 100 seeded random tiles per configuration + 7 directed tiles |
| Output protocol | Randomized backpressure; stability and ordering checks |
| Input protocol | Randomized gaps, continuous input |
| Reset | Reset with pending product; reset while output stalled |
| Parametric elaboration | TILE 1, 2, 3, 4; INT4/INT8; 16/24/32-bit accumulators |
| Counter accounting | Active cycles and input/output stall cycles checked independently |

## Verified CI results

**PASS** — [GitHub Actions run #2](https://github.com/Hari-ma/tensorcore-rtl-lab/actions/runs/52369547714), tested RTL commit `a394d82`.

| Configuration | Completed tiles | Checked outputs | K=255 benchmark cycles |
|---|---:|---:|---:|
| 4×4, INT8, ACC32 | 107 | 1,712 | 272 |
| 2×2, INT8, ACC16 | 107 | 428 | 260 |
| 3×3, INT4, ACC24 | 107 | 963 | 265 |
| 1×1, INT8, ACC32 | 107 | 107 | 257 |
| **Total** | **428** | **3,210** | — |

Verilator lint passed; Icarus Verilog simulations passed; Yosys generic synthesis completed with **13,379 generic logic cells and zero check problems** for the default tile. The 4×4 benchmark recorded 4,080 MACs over 272 active cycles (15 MACs/cycle end-to-end). This is simulation evidence, not physical timing or silicon PPA.

[Download simulation evidence](https://github.com/Hari-ma/tensorcore-rtl-lab/actions/runs/52369547714/artifacts/18080597868) (VCD waveforms, logs, tool versions, vectors and JSON netlist; GitHub artifact retention applies).

## Analytical performance (before physical implementation)

With no stalls and K>0, the tile consumes K input cycles, one final-product retirement cycle and TILE² output cycles. Command acceptance is excluded from the measured active-cycle interval.

| K=255, TILE=4 | Parallel tile | Idealized serial one-MAC baseline |
|---|---:|---:|
| Useful MACs | 4,080 | 4,080 |
| Active cycles | 272 | 4,097 |
| Peak compute MACs/cycle | 16 | 1 |

This yields a **15.06× analytical cycle-count ratio**, not a measured speedup in clock frequency, power, silicon area, or application runtime. Input/output stalls add one cycle each under this interface. See [architecture details](docs/architecture.md) for the contract and [interview guide](docs/interview-guide.md) for design trade-offs.

## Layout

```text
rtl/tensor_tile.sv              Synthesizable processing tile + controller
tb/tb_tensor_tile.sv            Self-checking SV testbench
model/reference.py              Bit-exact Python golden model + vectors
model/test_reference.py         Golden-model unit tests
scripts/compare_throughput.py   Analytical throughput comparison
docs/architecture.md            Interface, timing, design rationale
docs/interview-guide.md         Review and extension questions
reports/local-validation.md     Verified CI results and limitations
.github/workflows/rtl-ci.yml     Reproducible CI
Makefile                         Build and regression commands
```

## Scope

This is an educational integer GEMM tile accelerator, not a complete GPU, CUDA core, actual NVIDIA Tensor Core, or production ASIC. No DRAM interface, instruction scheduler, floating-point support, timing closure, or foundry PPA is claimed. Generic Yosys synthesis does not establish physical timing, area or power. Review and explain the design, reproduce the verification and extend it before presenting it in an interview.
