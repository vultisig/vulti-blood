#!/usr/bin/env python3
"""broken.py DIR [NAME ...]: copies of blood/sjson in DIR, each with one thing wrong in what
makes it quick, built and run through tests/fuzz.rs and tests/escaped.rs at
VB_DIFF_CASES (100,000). Each must fail, the control must pass. (Not among them: `Val.text` without the wipe
between two texts. `Room.wipe` wipes the whole block at the end, so nothing sees it
from outside. Nor what `unescape` writes past a text's end and clears at once: whoever
has the block wipes all of it. Nor a sound text that `sound` takes for a bad one: the
slower reader behind it then looks again.) Build the tests first
(`cargo test --release -p vb-sjson --no-run`); CARGO_TARGET_DIR as for that."""
import concurrent.futures, contextlib, glob, os, re, shutil, subprocess, sys, threading

root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
work = os.path.abspath(sys.argv[1])
target = os.environ.get("CARGO_TARGET_DIR", root + "/target")
M = [
    ("control", "", ""),
    ("a ':' is a digit", "0x7676767676767676", "0x7575757575757575"),
    ("bytes past ASCII are digits", "((t + 0x7676767676767676) | t)", "(t + 0x7676767676767676)"),
    ("the last digits are not looked at", "while i < src.len() && is_digit(src[i]) { i = i + 1 }", "if i < src.len() && is_digit(src[i]) { i = src.len() }"),
    ("2^64 is a u64", "x == 1844674407370955161 && d > 5", "x == 1844674407370955161 && d > 6"),
    ("2^64 - 1 is none", "x == 1844674407370955161 && d > 5", "x == 1844674407370955161 && d > 4"),
    ("one power of ten wrong", " 1e287,", " 1.0000000000000002e287,"),
    ("digits past a u64 are not counted", "let exponent = (end - i).to_i64()", "let exponent: i64 = 0"),
    ("the fraction's digits are not counted", "exponent = exponent - (to - from).to_i64()", "exponent = exponent"),
    ("a number's exponent goes unseen", "kind, escaped: exponent, broken", "kind, escaped: false, broken"),
    ("0x1f in a text", "std.simd.u8x16.splat(32)", "std.simd.u8x16.splat(31)"),
    ("0x1f in a long text", "std.simd.u8x32.splat(32)", "std.simd.u8x32.splat(31)"),
    ("32 bytes of a long text where 31 are left", "        let m = stops(src, i)\n        if m", "        let m = if i + 63 == src.len() { 0 } else { stops(src, i) }\n        if m"),
    ("the second half of 64 bytes is not looked at", "stops(src, i) | (stops(src, i + 32) << 32)", "stops(src, i)"),
    ("a run of backslashes begins at an even place", "- b) ^ 0xAAAAAAAAAAAAAAAA) & b", "- b) ^ 0x5555555555555555) & b"),
    ("each backslash begins an escape", "((((b << 1) | 0xAAAAAAAAAAAAAAAA) - b) ^ 0xAAAAAAAAAAAAAAAA) & b", "b"),
    ("the byte after an escape at the end of 64 is read again", "if p + 2 > next { next = p + 2 }", ""),
    ("a long piece loses its end", "if p - from > 32 {", "if p - from > 33 {"),
    ("what follows the last escape of 64 is lost", "o = o + (end - from)", "o = o + (end - from) - 1"),
    ("0x1f in a very long document", "std.simd.i8x32.splat(33)", "std.simd.i8x32.splat(32)"),
    ("a backslash in one goes unseen", "| (v == std.simd.i8x32.splat(92))", ""),
    ("nor is its UTF-8 looked at", "if end == NONE || !std.bytes.is_valid_utf8(src[at..end]) {", "if end == NONE {"),
    ("0x1f at a text's end", "src[i] >= 32 && src[i] != '\"'", "src[i] >= 31 && src[i] != '\"'"),
    ("every document is UTF-8", "std.bytes.is_valid_utf8(src))", "true)"),
    ("text is not checked", "try { std.bytes.validate_utf8(src)? } catch { std.Malformed { .. } => return .None }", ""),
    ("low halves are sound", "(hex4(src, i + 2) & 0xF800) == 0xD800", "(hex4(src, i + 2) & 0xFC00) == 0xD800"),
    ("any escape", "escaped = true\n        i = if short_escape(src[i + 1]) != 0 {", "escaped = true\n        i = if short_escape(src[i + 1]) != 0 || src[i + 1] == 'v' {"),
    ("any escape in a long text", "if short_escape(src[p + 1]) == 0 {", "if short_escape(src[p + 1]) == 0 && src[p + 1] != 'v' {"),
    ("a slash is no escape", ", 47,", ", 0,"),
    ("the last piece is one short", "while i + 16 <= raw.len() {", "while i + 15 <= raw.len() {"),
    ("after an escape one byte is lost", "            from = p + 2\n", "            from = p + 3\n"),
    ("\\u of three digits", "for k in i + 2..i + 6", "for k in i + 2..i + 5"),
    ("an escape is not marked", "        escaped = true\n", ""),
    ("an escape in a long text is not marked", "(sound_long(src, i), true)", "(sound_long(src, i), false)"),
    ("members out of order are missed", "if at >= names.len() { at = 0 }", "if at >= names.len() { break }"),
    ("a member given twice is let by", "if out[at].is_some() { return .None }", ""),
    ("the count of what is left for a while is lost", "if open != NONE { nodes[open].count = count }", ""),
    ("a list is taken for an object after one in it", "object = nodes[open].kind == .Object", ""),
]
M = [m for m in M if len(sys.argv) < 3 or m[0] in sys.argv[2:]]
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1")
one_at_a_time = threading.Lock()
ext = "dylib" if sys.platform == "darwin" else "so"


def test(name):
    found = [f for f in glob.glob(f"{target}/release/**/{name}-*", recursive=True) if "vb-sjson" in f or "/deps/" in f]
    found = [f for f in found if re.search(name + r"-[0-9a-f]{16}$", f)]
    return max(found, key=os.path.getmtime)


def run(i):
    name, old, new = M[i]
    d = f"{work}/broken{i}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(root + "/blood/sjson", d + "/sjson", ignore=shutil.ignore_patterns(".blood"))
    p = d + "/sjson/sjson.blood"
    s = open(p).read()
    assert not old or s.count(old) == 1, (name, s.count(old))
    open(p, "w").write(s.replace(old, new) if old else s)
    lib = f"{d}/libvb_sjson.{ext}"
    b = subprocess.run(["blood", "build", "sjson", "--release", "--emit", "cdylib", "-o", lib], cwd=d + "/sjson", env=env, capture_output=True, text=True)
    if b.returncode:
        return name, "NOT BUILT " + (b.stdout + b.stderr)[-300:], False
    e = dict(env, VB_BLOOD_LIB_SJSON=lib, CARGO_MANIFEST_DIR=root + "/harness/sjson")
    e.setdefault("VB_DIFF_CASES", "100000")
    said, failed = [], False
    # The modules' own libraries are not these copies: their test is left out.
    for t, more in (("fuzz", ["--skip", "the_modules"]), ("escaped", [])):
        # Every run of `escaped` builds its program in one place.
        with one_at_a_time if t == "escaped" else contextlib.nullcontext():
            o = subprocess.run([test(t), "--nocapture", "--test-threads=1", *more], cwd=root + "/harness/sjson", env=e, capture_output=True, text=True, errors="replace")
        failed |= o.returncode != 0
        n = [(int(a) + int(b), int(c), w) for w, a, b, c in re.findall(r"^(.*?): (\d+) accepted, (\d+) refused, (\d+) differ", o.stdout, re.M)]
        said += [f"{w} {c} of {n}" for n, c, w in n if c] or ([f"{t} fails"] if o.returncode else [])
    return name, "; ".join(said) or "all pass", failed


bad = 0
with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as x:
    for name, said, failed in x.map(run, range(len(M))):
        ok = failed != (name == "control")
        bad += not ok
        print(("caught " if failed else "passes ") if ok else "WRONG  ", f"{name}: {said}", flush=True)
print(f"{bad} wrong")
sys.exit(bad > 0)
