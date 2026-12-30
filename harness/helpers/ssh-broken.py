#!/usr/bin/env python3
"""Proves that `ssh` can fail: deliberately broken copies of
blood/helpers/ssh_agent, built outside the repository's sources, each run
through `ssh cases`, `chars` and a short `fuzz`. Every one must be caught, and
`none` must pass.
    python3 -I harness/helpers/ssh-broken.py <scratch folder> [copy ...]"""
import os, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COPIES = {
    "none": None,
    "trim_end": ("key.blood", "while to > from && bytes[to - 1] == ' ' { to = to - 1 }", ""),
    "trim_odd_end": ("key.blood", "if end == kept.len() { kept } else { kept[..end].clone() }", "kept"),
    "trim_odd_start": ("key.blood", "if space && kept.is_empty() { continue }", ""),
    "delete_is_visible": ("key.blood", "b < 0x20 || b > 0x7E", "b < 0x20 || b > 0x7F"),
    "one_letter_more": ("key.blood", "let odd = digits.len() % 4 == 1", "let odd = false"),
    "inner_equals": ("key.blood", 'if digits.contains("=") { return .None }', ""),
    "second_word": ("key.blood", "word(line, k1)?", "word(line, k0)?"),
    "wide_space": ("key.blood", "        if text.byte(at) >= 0x80 {", "        if text.byte(at) >= 0xF0 {"),
    "head_of_a_key": ("key.blood", "nistp256\\x00\\x00\\x00\\x41", "nistp256\\x00\\x00\\x00\\x40"),
    "head_of_a_signature": ("key.blood", "\\x00\\x00\\x00\\x40", "\\x00\\x00\\x00\\x41"),
    "sign_byte": ("wire.blood", "if sign { out.push_byte(0) }", ""),
    "hidden": ("signable.blood", "(0x200B, 0x200F), ", "(0x200C, 0x200F), "),
    "count_of_keys": ("agent.blood", "out.push_u32_be(keys.len().to_u32())", "out.push_u32_be(1)"),
}
out = Path(sys.argv[1]).resolve()
env = dict(os.environ, PATH=f"{Path.home()}/.cargo/bin:{os.environ['PATH']}:{Path.home()}/.blood/bin")
missed = 0
for name in sys.argv[2:] or COPIES:
    edit, at = COPIES[name], out / name
    if at.exists(): shutil.rmtree(at)
    src = at / "ssh_agent"
    src.mkdir(parents=True)
    for f in (ROOT / "blood/helpers/ssh_agent").glob("[a-z]*.blood"): shutil.copy(f, src)
    (at / "workspace.blood").write_text('Workspace { members: ["ssh_agent"] }\n')
    if edit:
        text = (src / edit[0]).read_text()
        assert text.count(edit[1]) == 1, (name, text.count(edit[1]))
        (src / edit[0]).write_text(text.replace(edit[1], edit[2]))
    p = subprocess.run(["blood", "build", "ssh_agent", "--release", "--emit", "staticlib", "-o", str(at / "libvb_ssh.a")], cwd=at, env=env, capture_output=True, text=True)
    if p.returncode:
        print(f"{name}: DOES NOT BUILD\n{(p.stdout + p.stderr)[-600:]}"); missed += 1; continue
    p = subprocess.run(["cargo", "build", "--offline", "--locked", "--release", "-q", "-p", "vb-helpers", "--bin", "ssh", "--message-format=json"], cwd=ROOT, env=dict(env, VB_HELPERS_LIBS=str(at)), capture_output=True, text=True)
    assert p.returncode == 0, p.stderr
    exe = next(l.split('"executable":"')[1].split('"')[0] for l in p.stdout.splitlines() if '"executable":"' in l)
    said = {}
    for how in (["cases"], ["chars"], ["fuzz", "100000", "5"]):
        r = subprocess.run([exe, *how], cwd=at, env=env, capture_output=True, text=True)
        last = (r.stdout.strip().splitlines() or ["nothing said"])[-1]
        if r.returncode: said[how[0]] = last.split(" mismatches")[0] if "mismatches" in last else "stopped"
    fine = bool(said) == bool(edit)
    missed += not fine
    print(f"{name}: {'caught, ' + ', '.join(f'{k} {v}' for k, v in said.items()) if said else 'passes'}{'' if fine else '  <-- WRONG'}", flush=True)
sys.exit(missed != 0)
