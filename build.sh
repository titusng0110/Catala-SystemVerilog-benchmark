#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
  printf 'Usage: %s PATH-TO-CATALA-INSTALL-PREFIX\n' "$0" >&2
  exit 2
fi
prefix=$(cd "$1" && pwd)
root=$(CDPATH= cd "$(dirname "$0")" && pwd)
compiler="$prefix/bin/catala"
clerk="$prefix/bin/clerk"
stdlib="$prefix/lib/catala/runtime"
export OCAMLPATH="$prefix/lib${OCAMLPATH:+:$OCAMLPATH}"
examples_revision=7a54cf7ab49c374352e3aa6508bf06f71212e3c6

cd "$root"
mkdir -p build results
if [ ! -e examples ]; then
  git clone --no-checkout https://github.com/CatalaLang/catala-examples.git examples
  git -C examples checkout --detach "$examples_revision"
fi
if [ ! -d examples/.git ] || [ "$(git -C examples rev-parse HEAD)" != "$examples_revision" ]; then
  printf 'examples must be a clean checkout at %s\n' "$examples_revision" >&2
  exit 2
fi
if [ -n "$(git -C examples status --porcelain --untracked-files=no)" ]; then
  printf 'examples has modified tracked files\n' >&2
  exit 2
fi

(
  cd examples
  "$clerk" build --backend ocaml --obj --exe "$compiler" \
    --build-dir _build/tax-benchmark --target-dir _targets/tax-benchmark impot-revenu
  "$compiler" --systemverilog --disable-warnings --stdlib "$stdlib" \
    -I 'impot_revenu:impot_revenu/tests:smic:prologue_france' \
    -s CalculRevenuQuotienté -o ../build/tax.sv impot_revenu/impot_revenu.catala_fr
)

python3 - <<'PY_HASH'
from hashlib import sha256
from pathlib import Path
expected = "8110d1bf37ed577a2cf086f33a565d3b4d35ec7ccace8458cdddbe2755b17897"
if sha256(Path("build/tax.sv").read_bytes()).hexdigest() != expected:
    raise SystemExit("Generated RTL differs from the pinned benchmark. Check the Catala revision and input packing.")
PY_HASH

python3 src/native_build.py
cd build
"${CXX:-c++}" -O3 -std=c++17 -o generate ../src/generate.cpp
./generate
iverilog -g2012 -s bench -o benchmark.vvp tax.sv ../src/icarus.sv
verilator --cc --exe --build -j 6 --threads 1 -CFLAGS "-O3 -std=c++17" \
  --top-module catala_CalculRevenuQuotiente --Mdir obj_tax tax.sv "$root/src/verilator.cpp"
verilator --cc --exe --build -j 6 --threads 8 -Wno-fatal \
  -CFLAGS "-O3 -std=c++17 -DBENCH_MODEL_THREADS=8" \
  --top-module catala_CalculRevenuQuotiente --Mdir obj_tax_t8 tax.sv "$root/src/verilator.cpp"
