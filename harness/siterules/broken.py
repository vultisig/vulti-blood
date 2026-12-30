#!/usr/bin/env python3
"""Proves that the harness can fail: broken copies of blood/sites, built outside
the repository's sources. Every one must be caught, and `none` must pass.
    python3 -I harness/siterules/broken.py <scratch folder> [copy ...]"""
import os, re, shutil, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
S, R = "sites.blood", "rules.blood"
COPIES = {
    "none": None,
    "scheme_anywhere": (S, "b[to - 1] == ':' && to + 1", "to + 1"),
    "query_is_host": (S, "'/', '?', '#') }", "'/', '#', '#') }"),
    "backslash": (S, "if std.bytes.find_byte_opt(b[from..to], '\\\\').is_none() { from = from + i + 1 }", "from = from + i + 1"),
    "first_at": (S, "std.bytes.rfind_byte(b[from..to], '@')", "std.bytes.find_byte_opt(b[from..to], '@')"),
    "port_letters": (S, "for c in b[at + 1..to] { if c < '0' || c > '9' { return to } }", ""),
    "bracket_port": (S, "if close + 1 < to && b[close + 1] == ':' { at = close + 1 }", ""),
    "second_trim": (S, "let (f2, t2) = trimmed(b, f, end)", "let (f2, t2) = (f, end)"),
    "zero_width_space": (S, "e <= 0x8B", "e <= 0x8A"),
    "separators": (S, "|| c >= 0x1C {", "|| c == 0x20 {"),
    "greek_letters": (S, "c <= 0x1FFF", "c <= 0x1FEF"),
    "sigma": (S, "if c == 0x3C2 { 0x3C3 } else { c }", "c"),
    "last_dot": (S, "if host.byte(host.len() - 1) == '.' { return .Some(host[..host.len() - 1].clone()) }", ""),
    "www_of_a_suffix": (S, "if sites.rules.site_of_login(host[4..]) == sites.rules.site_of_login(host) { host[4..] } else { host[0..host.len()] }", "host[4..]"),
    "address_is_cut": (S, "if digits { return .None }", ""),
    "dots_in_front": (S, "while from < name.len() && name[from] == '.' { from = from + 1 }", ""),
    "final_sigma": (S, "if name.is_ascii() { lower(name) } else { sites.text.lower(name) }", "lower(name)"),
    "web_without_host": (S, "is_web(b[from..to]) && typed_host(text[from..to]).is_some()", "is_web(b[from..to])"),
    "vertical_tab": (S, "(b[to] >= 0x09 && b[to] <= 0x0D)", "b[to] == 0x09 || b[to] == 0x0A || b[to] == 0x0D"),
    "shared_hosting": (R, '"okta.com", ', '"okta.org", '),
    "password_left": (S, "    defer text.zeroize()\n", ""),
}
out = Path(sys.argv[1]).resolve()
env = dict(os.environ, VS_CASES=os.environ.get("VS_CASES", "20000"))
missed = 0
for name in sys.argv[2:] or COPIES:
    edit, src = COPIES[name], out / name / "sites"
    if src.exists(): shutil.rmtree(src)
    src.mkdir(parents=True)
    for f in (HERE.parent.parent / "blood/sites").glob("[a-z]*.blood"): shutil.copy(f, src)
    if edit:
        text = (src / edit[0]).read_text()
        assert text.count(edit[1]) == 1, (name, text.count(edit[1]))
        (src / edit[0]).write_text(text.replace(edit[1], edit[2]))
    lib = out / name / "lib"
    b = subprocess.run([HERE / "build-blood.sh"], env=dict(env, VS_SRC=str(src), VS_OUT=str(lib)), capture_output=True, text=True)
    if b.returncode:
        print(f"{name}: DOES NOT BUILD\n{(b.stdout + b.stderr)[-600:]}"); missed += 1; continue
    r = subprocess.run(["cargo", "test", "--offline", "--locked", "--no-fail-fast", "--", "--nocapture", "--test-threads=1"], cwd=HERE, env=dict(env, VS_BLOOD_LIB_DIR=str(lib)), capture_output=True, text=True)
    if "test result:" not in r.stdout:
        print(f"{name}: THE TESTS DID NOT RUN\n{(r.stdout + r.stderr)[-600:]}"); missed += 1; continue
    n = sum(int(x) for x in re.findall(r"^(?:random|by hand|characters): compared=\d+ mismatches=(\d+)", r.stdout, re.M))
    of = sorted(set(re.findall(r"^[a-z ]+, (\w+): .* mismatches=[1-9]", r.stdout, re.M)))
    fine = bool(r.returncode) == bool(edit)
    missed += not fine
    print(f"{name}: {f'caught, {n} mismatches ' + ' '.join(of) if r.returncode else 'passes'}{'' if fine else '  <-- WRONG'}", flush=True)
sys.exit(missed != 0)
