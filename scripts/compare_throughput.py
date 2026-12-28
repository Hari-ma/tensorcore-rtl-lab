#!/usr/bin/env python3
"""Analytical cycle comparison (not a hardware clock-frequency/PPA benchmark)."""
import argparse
p=argparse.ArgumentParser(description=__doc__)
p.add_argument("--tile",type=int,default=4)
p.add_argument("--k",type=int,default=255)
a=p.parse_args()
if a.tile < 1 or a.k < 0:
    p.error("tile must be positive and K nonnegative")
pe=a.tile*a.tile
macs=pe*a.k
parallel=a.k+int(a.k>0)+pe
scalar=macs+int(a.k>0)+pe
print(f"Tile: {a.tile}x{a.tile} | K={a.k} | useful MACs={macs}")
print(f"Tile accelerator (no stalls): {parallel} cycles")
print(f"Idealized one-MAC baseline (no stalls): {scalar} cycles")
print(f"Analytical cycle ratio: {scalar/parallel:.2f}x")
print(f"Peak compute lane rate: {pe} MACs/cycle; end-to-end: {macs/parallel:.3f} MACs/cycle")
