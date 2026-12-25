#!/usr/bin/env python3
"""Proves that the harness can fail where the port takes a short way: broken
copies of blood/password_import, built outside the repository's sources, against
the Kotlin. Every one must be caught, and `none` must pass.
    python3 -I harness-password_import/broken.py <scratch folder> [copy ...]"""
import os, re, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
P, T = "password_import.blood", "text.blood"
COPIES = {
    "none": None,
    "clean_with_a_port": (P, "|| b == '.' || b == '-')", "|| b == '.' || b == '-' || b == ':')"),
    "www_without_a_dot": (P, " && b[3] == '.'", ""),
    "www_small_only": (P, "(b[0] | 32) == 'w'", "b[0] == 'w'"),
    "a_space_is_visible": (T, "b > 0x20 && b < 0x7F", "b >= 0x20 && b < 0x7F"),
    "more_is_visible": (T, "b > 0x20 && b < 0x7F", "b > 0x20"),
    "one_end_only": (T, "visible(s.byte(0)) && visible(s.byte(s.len() - 1))", "visible(s.byte(0))"),
    "capitals_stay": (T, "out.push(std.text.ascii_lower_str(s))", "out.push(s)"),
    "commas_in_quotes": (P, "} else if !quoted && c == ','", "} else if c == ','"),
}
out = Path(sys.argv[1]).resolve()
env = dict(os.environ, PATH=f"{Path.home()}/.blood/bin:{os.environ['PATH']}")
missed = 0
for name in sys.argv[2:] or COPIES:
    edit, src = COPIES[name], out / name / "password_import"
    if src.exists(): shutil.rmtree(src)
    src.mkdir(parents=True)
    for f in (ROOT / "blood/password_import").glob("[a-z]*.blood"): shutil.copy(f, src)
    if edit:
        text = (src / edit[0]).read_text()
        assert text.count(edit[1]) == 1, (name, text.count(edit[1]))
        (src / edit[0]).write_text(text.replace(edit[1], edit[2]))
    lib = out / name / f"libvb_password_import.{'dylib' if sys.platform == 'darwin' else 'so'}"
    b = subprocess.run(["blood", "build", "password_import", "--release", "--emit", "cdylib", "-o", str(lib)], cwd=src, env=env, capture_output=True, text=True)
    if b.returncode:
        print(f"{name}: DOES NOT BUILD\n{(b.stdout + b.stderr)[-600:]}"); missed += 1; continue
    r = subprocess.run(["cargo", "test", "--offline", "--locked", "--release", "-p", "vb-password-import", "--", "--nocapture"], cwd=ROOT,
                       env=dict(env, VB_BLOOD_LIB_PASSWORD_IMPORT=str(lib), VB_DIFF_SEED="1"), capture_output=True, text=True)
    if "test result:" not in r.stdout:
        print(f"{name}: THE TESTS DID NOT RUN\n{(r.stdout + r.stderr)[-600:]}"); missed += 1; continue
    n = sum(int(x) for x in re.findall(r"Blood and Kotlin.*?(\d+) mismatches", r.stdout))
    fine = bool(r.returncode) == bool(edit)
    missed += not fine
    print(f"{name}: {f'caught, {n} mismatches' if r.returncode else 'passes'}{'' if fine else '  <-- WRONG'}", flush=True)
sys.exit(missed != 0)
