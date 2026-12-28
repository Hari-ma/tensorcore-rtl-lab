# Local validation status

- Python golden-model tests: 5 passed (known matrix, K=0, signed extremes, modular wrapping, deterministic vectors).
- Default vector generation: 107 test tiles and 1,712 expected output elements, seed 2026.
- Analytical comparison: 4×4, K=255, 4,080 useful MACs; 272 no-stall active cycles; idealized serial baseline 4,097 active cycles; ratio 15.06×.
- RTL simulation, lint and generic synthesis: pending execution in GitHub Actions. The local authoring environment did not include Icarus Verilog, Verilator or Yosys.
- No timing closure, gate-level simulation, formal proof or technology-specific PPA has been performed.

The CI log and downloaded artifacts, not the analytical estimate, are the evidence of hardware simulation and synthesis.

Additional local checks: generated and validated the vector-file structure for all four configured parameter sets (428 tiles, 3,210 output expectations); parsed workflow YAML; performed a Makefile dry-run for all regression configurations. These checks establish fixture and build-script consistency, not execution of RTL.
