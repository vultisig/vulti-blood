"""Copy the production declarations, retaining overflow mode and integer widths."""
from pathlib import Path
import shutil
import sys

root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
package = out / "apps/vproof"
package.mkdir(parents=True, exist_ok=True)
shutil.copyfile(here / "package.blood", package / "package.blood")
for name in ("proofs", "specs"):
    shutil.copytree(here / name, package / name, dirs_exist_ok=True)


def take(path, name):
    text = (root / "blood" / path).read_text()
    node = text.index("\nfn " + name + "(")
    start = text.rindex("@inline(always)", 0, node)
    end = text.index("\n", node + 1)
    source = text[start:end]
    if not source.endswith("}") or "@overflow(wrap)" not in source or source.count("fn ") != 1:
        raise ValueError(f"Unexpected declaration for {name} in {path}")
    return source


digit = take("shares/json.blood", "digit")
sign = take("p384/mont.blood", "sign_mask")
if take("shares/p384_mont.blood", "sign_mask") != sign:
    raise ValueError("The two P-384 sign_mask implementations diverged")
(package / "body.blood").write_text(f"namespace vproof\n{digit}\n{sign}\n")
