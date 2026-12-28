"""Bit-exact integer golden model; Python integers are wrapped to ACC_W."""
import random
from pathlib import Path
import argparse

def signed_wrap(value, bits):
    return ((value + (1 << (bits - 1))) % (1 << bits)) - (1 << (bits - 1))

def gemm(a_columns, b_rows, tile, acc_w=32):
    assert len(a_columns) == len(b_rows)
    assert all(len(v) == tile for v in a_columns + b_rows)
    return [[signed_wrap(sum(a[r] * b[c] for a, b in zip(a_columns, b_rows)), acc_w)
             for c in range(tile)] for r in range(tile)]

def vectors(tile, width, k_w, count, seed):
    rng = random.Random(seed)
    lo, hi = -(1 << (width-1)), (1 << (width-1))-1
    max_k = (1 << k_w)-1
    yield [], []
    yield [[lo]*tile], [[lo]*tile]
    yield [[lo]*tile], [[hi]*tile]
    yield [[hi]*tile], [[hi]*tile]
    yield [[(-1 if i%2 else 1) for i in range(tile)]], [[i%2 for i in range(tile)]]
    yield [[lo]*tile for _ in range(max_k)], [[lo]*tile for _ in range(max_k)]
    yield [[0]*tile for _ in range(3)], [[hi]*tile for _ in range(3)]
    for _ in range(count):
        k = rng.randint(0, min(max_k, 48))
        yield ([[rng.randint(lo, hi) for _ in range(tile)] for _ in range(k)],
               [[rng.randint(lo, hi) for _ in range(tile)] for _ in range(k)])

def write_vectors(path, tile, data_w, acc_w, k_w, count, seed):
    cases = list(vectors(tile, data_w, k_w, count, seed))
    with Path(path).open("w") as f:
        f.write(f"{len(cases)}\n")
        for a, b in cases:
            f.write(f"{len(a)}\n")
            for av, bv in zip(a,b):
                f.write(" ".join(map(str, av + bv))+"\n")
            f.write(" ".join(str(x) for row in gemm(a,b,tile,acc_w) for x in row)+"\n")
    print(f"Generated {len(cases)} tiles; {len(cases)*tile*tile} expected outputs; seed={seed}")

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--tile", type=int, default=4)
    p.add_argument("--data-w", type=int, default=8)
    p.add_argument("--acc-w", type=int, default=32)
    p.add_argument("--k-w", type=int, default=8)
    p.add_argument("--count", type=int, default=100)
    p.add_argument("--seed", type=int, default=2026)
    a = p.parse_args()
    write_vectors(a.out,a.tile,a.data_w,a.acc_w,a.k_w,a.count,a.seed)
