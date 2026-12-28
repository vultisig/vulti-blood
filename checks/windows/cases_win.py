"""cases_win.py REPOSITORY OUT     OUT/mac/differential (and OUT/vectors, which it reads): a copy that builds for Windows: win_hooks.rs in the place of the C library's functions. The cases, the
released app's crates and Cargo.lock are as they are."""
import shutil, sys
from pathlib import Path
root, to = Path(sys.argv[1]), Path(sys.argv[2]); src, out = root / "mac/differential", to / "mac/differential"; shutil.rmtree(to, ignore_errors=True)
shutil.copytree(root / "vectors", to / "vectors"); shutil.copytree(src, out, ignore=shutil.ignore_patterns("target", "results"))
def change(name, *pairs):
    p = out / "src" / name; t = p.read_text(encoding="utf-8")
    for a, b in pairs:
        assert t.count(a) == 1, f"{name}: {a!r} is not there once"
        t = t.replace(a, b)
    p.write_text(t, encoding="utf-8", newline="\n")
change("main.rs", ("mod ssh;\n", "mod ssh;\nmod win_hooks;\n"), ("fn main() {\n", "fn main() {\n    win_hooks::install();\n"))
change("items.rs", ("static CLOCK: AtomicI64", "pub static CLOCK: AtomicI64"), ('#[cfg(not(target_os = "macos"))]\nunsafe fn real_time', '#[cfg(windows)]\nunsafe fn real_time(_: i32, _: *mut [i64; 2]) -> i32 { -1 }\n#[cfg(not(any(target_os = "macos", windows)))]\nunsafe fn real_time'))
shutil.copy(Path(__file__).with_name("win_hooks.rs"), out / "src")
