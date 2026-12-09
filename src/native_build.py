from pathlib import Path
from shutil import copyfile
import subprocess
root = Path(__file__).resolve().parent.parent
base = root / "examples/_build/tax-benchmark"
caml_source = root / "src/native.ml"
sources = {
    p.stem: p for p in base.rglob("*.ml")
    if p.with_suffix(".cmx").is_file()
}
seen, ordered = set(), []
def visit(module):
    if module in seen or module not in sources:
        return
    seen.add(module)
    path = sources[module]
    raw = subprocess.check_output(["ocamldep", "-modules", path], text=True)
    for dep in raw.split(":", 1)[1].split():
        visit(dep)
    ordered.append(path.with_suffix(".cmx"))
visit("Impot_revenu")
assert ordered and ordered[-1].stem == "Impot_revenu"
dirs = sorted({p.parent for p in ordered})
command = ["ocamlfind", "ocamlopt", "-O3", "-linkpkg", "-package", "catala.runtime_ocaml"]
for directory in dirs:
    command += ["-I", str(directory)]
# Keep OCaml object output in the build directory as well.
build = root / "build"
copyfile(caml_source, build / "native.ml")
command += [*map(str, ordered), "native.ml", "-o", "native"]
subprocess.run(command, cwd=build, check=True)
