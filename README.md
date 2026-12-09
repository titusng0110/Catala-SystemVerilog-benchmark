# Catala SystemVerilog benchmark

This benchmark evaluates **10,000,000 reproducibly generated inputs** to
`CalculRevenuQuotienté`, the exceptional or deferred income quotient scope from
the French income-tax example in [Catala's examples repository](https://github.com/CatalaLang/catala-examples/blob/7a54cf7ab49c374352e3aa6508bf06f71212e3c6/impot_revenu/cgi_revenus.catala_fr#L4611).
The scope computes net income and a quotient coefficient and returns the
deduction and income category. The inputs are synthetic. The full
`impot_revenu` program currently hits the SystemVerilog backend's
variable-length `filter` restriction, so the comparison covers this one
supported scope.

## Results

| Engine | Wall time | Cases per second |
| --- | ---: | ---: |
| Catala native OCaml | 0.268497 s | 37,244,323 |
| Icarus Verilog | 90.524248 s | 110,468 |
| Verilator (--threads 1) | 0.262251 s | 38,131,463 |
| Verilator (--threads 8) | 0.262735 s | 38,061,140 |

Each configuration processed all 10,000,000 cases and returned the same rolling
checksum, `1c777affef26edfb`. The checksum incorporates all four logical output
fields in dataset order. The RTL runners check the `fatal` output on every
case.

The eight-thread Verilator configuration took **0.2% longer**
than the single-thread configuration on this run. Each configuration reads
the cases sequentially through one model instance. Wall time includes
buffered input reads, decoding, evaluation, and checksum computation. Build
time, dataset generation, and the executable warm-up are excluded.

The console output, CPU times, and artifact checksums are in [output.txt](output.txt).

## Reproduce the benchmark

Use an OCaml environment with Catala's dependencies, a C++17-capable
compiler, GNU Make, Python 3.9 or newer, Ninja, Icarus Verilog, and Verilator.

1. Check out [Catala-SystemVerilog at `a27f3e0d`](https://github.com/titusng0110/Catala-SystemVerilog/tree/a27f3e0d82881873c8e4c5d4f73c233662659621)
   and run `dune build catala.install` from that checkout.
2. Run these commands from the benchmark repository with the OCaml environment
   active.

```sh
./build.sh /path/to/Catala-SystemVerilog/_build/install/default
python3 src/run.py --json results/full.json
```

The build script checks out `catala-examples` at
`7a54cf7ab49c374352e3aa6508bf06f71212e3c6`, builds the native tax module through
Clerk, emits the selected SystemVerilog scope, and builds the Icarus runner
and both Verilator configurations. It checks the SHA-256 of the emitted
`build/tax.sv` against the pinned build. The timed simulator harnesses
instantiate the circuit module directly, with the generated `FORMAL` and
`SIM` blocks disabled.

For an existing clean `examples` checkout from an earlier benchmark, update
it to the pinned revision before rebuilding.

```sh
git -C examples fetch origin master
git -C examples checkout --detach 7a54cf7ab49c374352e3aa6508bf06f71212e3c6
```

The generator writes a 160,000,000-byte dataset using seed `0xca7a1a2026`.
Each 16-byte big-endian row contains the income and deduction in cents, the
tax year, the normal due year, the tax regime, the income timing, and the
income category. The generator also varies the annuity subtype when that
category applies.

The benchmark warms the dataset's page cache and runs a 1,000-case warm-up
on each executable before timing. Every configuration reads the same input
stream sequentially and reuses one program or circuit model for the full
batch. The Verilator comparison changes only the generated model's
[`--threads` setting](https://verilator.org/guide/latest/exe_verilator.html#cmdoption-threads).
To check the setup quickly, run `python3 src/run.py --rows 100000`.

## Measurement environment

- Apple M5 with 10 CPU cores and 16 GB RAM, macOS 27.2.1
- OCaml 5.3.0
- Icarus Verilog 14.0 development build, `s20260301-1280-g587c03399-dirty`
- Verilator 5.055 development build, `v5.054-356-ga53cbcd6f`

## License

The benchmark generator, harnesses, and scripts are [MIT-licensed](LICENSE).
Catala and its French income-tax example are fetched from their upstream
repositories and retain their [Apache 2.0 license](https://github.com/CatalaLang/catala-examples/blob/7a54cf7ab49c374352e3aa6508bf06f71212e3c6/LICENSE.txt).
