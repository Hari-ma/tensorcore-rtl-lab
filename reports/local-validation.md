# Validation and synthesis evidence

**Successful CI:** [Run #2](https://github.com/Hari-ma/tensorcore-rtl-lab/actions/runs/52369547714) · RTL commit `a394d82e15db4756fed389f19f19cd955eff10c0`.

| Configuration | Tiles | Output checks | Input beats | Input stall cycles | Output stall cycles | Reset scenarios |
|---|---:|---:|---:|---:|---:|---:|
| T4 D8 A32 | 107 | 1712 | 2591 | 3539 | 3386 | 2 |
| T2 D8 A16 | 107 | 428 | 2684 | 3682 | 792 | 2 |
| T3 D4 A24 | 107 | 963 | 2541 | 3484 | 1795 | 2 |
| T1 D8 A32 | 107 | 107 | 2672 | 3643 | 134 | 2 |
| Total | 428 | 3210 | 10488 | 14348 | 6107 | 8 |

- Python golden-model tests: 5 passed for each configuration.
- RTL lint: passed.
- Self-checking simulations: all four configurations passed.
- Default tile synthesis: Yosys reported 13,379 generic logic cells, 16,532 wire bits, and zero structural check problems. This is not technology-mapped area or verified Fmax.
- Default 4×4 tile benchmark: 4,080 MACs in 272 active cycles at K=255, direct simulator observation. Peak 16 MACs/cycle, observed end-to-end 15 MACs/cycle for this benchmark. The 15.06× ratio compares observed cycles with an idealized analytical serial baseline, not a measured GPU speedup.
- First CI run passed lint and simulation but failed Yosys parsing of a SystemVerilog type cast. The output-mux cast was replaced with a synthesis-compatible sized cast and the entire CI run passed.
- [Download the generated evidence](https://github.com/Hari-ma/tensorcore-rtl-lab/actions/runs/52369547714/artifacts/18080597868). The ZIP contains four VCD waveforms, simulation and synthesis logs, tool versions, vector files, throughput summary, and generic Yosys netlist. Artifact availability is subject to GitHub retention.
- Limitations: no physical timing closure, gate-level simulation, formal proof, transistor-level design, silicon validation or technology-specific PPA. GitHub emitted a Node.js 20 deprecation warning for the v4 actions; this did not prevent the successful run.
