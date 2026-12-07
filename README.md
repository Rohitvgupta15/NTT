# NTT-256 Hardware Accelerator (ML-KEM / Kyber, q = 3329)

Verilog implementation of the 256-point Number Theoretic Transform used in ML-KEM,
using a single pipelined butterfly unit and RF/SRAM macros for coefficient and twiddle storage.

## Directory layout

```
rtl/
  arith/        modular add/sub/mult/reduction and the butterfly unit (BFU)
  core/         main design: address generator, twiddle memory, coefficient memory,
                pipelined NTT top (ntt_256_pipelined_sram.v), package.sv (include list)
  prototypes/   earlier versions: 2-point, 4-point, combinational/pipelined 256-point
macros/         memory macro simulation models (rf_sp_128, SRAM_128_12, SRAM_256_12)
tb/             testbenches
data/           test vectors and memory init files (input, golden output, twiddles, bank files)
scripts/        input_generator.py: random input + golden NTT + parity-bank files
build/          simulation output (generated, git-ignored)
```

## Running

Run everything from the repo root (testbenches load files from `data/` and write to `build/`).
VCS must be on your `PATH`.

```
make help          # list targets
make ntt256_sram   # main design: pipelined NTT-256 with RF macros
make coef          # coefficient_mem unit test
make twiddle       # twiddle_factor_mem unit test
make gen           # regenerate data/ (overwrites the current test vectors)
make clean
```

## Algorithm notes

- 7 stages (`stage` 0–6), 128 butterflies per stage. For stage `s` and butterfly `p`:
  `len = 128 >> s`, `k = p >> (7-s)`, `j = p & (len-1)`,
  `addr_u = 2*k*len + j`, `addr_v = addr_u + len`, `twiddle_idx = 2^s + k`.
- Coefficients are split into two banks by **address parity**:
  `bank = ^addr`, `row = addr[7:1]`. Because `addr_u` and `addr_v` differ in exactly one bit,
  u and v are always in different banks, so both can be read in the same cycle in every stage.
