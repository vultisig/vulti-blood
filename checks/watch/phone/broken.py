#!/usr/bin/env python3
"""broken.py [first] [last]: the phone's engine broken in one place at a time; phone.sh's test has to see each.

After phone.sh. Each copy is a library of its own, which the built programs load in place of the right one, with freed.c. JOBS (2) at a time."""
import os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
here = Path(__file__).resolve().parent; root = here.parents[2]; base = Path(os.environ.get("OUT", root / "target/watch-phone")); W, H = "wrist_wrist.blood", "wrist_helper.blood"
ALL = [
    (W, "b.push_u32_be(p.streams[i].sent)", "b.push_u32_be(p.streams[i].sent + 1)", "a data message's count"),
    (W, "if n != p.streams[i].taken ||", "if", "a count out of order is taken"),
    (W, "let chunk = p.most - HEAD - 4", "let chunk = p.most - HEAD", "a message larger than the link takes"),
    (W, "o.text(\"mark\", mark)", "o.text(\"mark\", p.name)", "the ask's mark"),
    (W, "o.num(\"epoch\", epoch.to_u64())", "o.num(\"epoch\", epoch.to_u64() + 1)", "the ask's epoch"),
    (W, "if !fits { p.no_unlock(); return }", "", "asked with a share of an old key"),
    (W, "if theirs.piece == p.coding[0].id {", "if theirs.piece != p.coding[0].id {", "whose piece it is"),
    (W, "if std.bytes.eq(now, p.pieces) { return }", "", "the same pieces again"),
    (W, "if home != p.home { return }", "", "another vault's pieces"),
    (W, "p.connect_at = now + AGAIN\n        } else", "\n        } else", "a lost offer is not made again"),
    (W, "mac.wire.put_flag(mut who, true)", "mac.wire.put_flag(mut who, false)", "anyone may answer the pinned code"),
    (W, "while has(taken, id) && id < 255 { id += 1 }", "", "an id that was used before"),
    (W, "o.map(\"owners\", v.owners)", "o.map(\"owners\", [])", "no owners in the enrolment"),
    (W, "if !v.mark.is_empty() { o.text(\"mark\", v.mark) }", "", "no mark in the enrolment"),
    (W, "if !v.decoy.is_empty() {", "if false {", "no second challenge"),
    (W, "if theirs.is_empty() { p.not_added(\"Denied\", now); return }", "if theirs.is_empty() { return }", "a refusal is not heard"),
    (W, "if !x.stream.is_empty() { p.bye(x.stream, \"Cancelled\") }", "", "the watch is not told of a cancel"),
    (W, "if m.maybe(\"mark\") is .Some(t) { marks.push(t) }", "", "which vault it left"),
    (W, "f.num(\"raw\", 1)", "", "no raw frames offered"),
    (W, "b.push_byte(t.piece)", "b.push_byte(0)", "a piece's name"),
    (H, "b.push_byte(id)\n    b.push_byte(host)", "b.push_byte(host)\n    b.push_byte(id)", "what the proof is over"),
    (H, "!= 1 { fail no(\"co-signer proof\") }", "== 9 { fail no(\"co-signer proof\") }", "a wrong proof is taken"),
    (H, "if !h.key.is_empty() || key.len() != 65", "if key.len() != 65", "a second part for one request"),
    (H, "if e.id != h.id || h.key.is_empty()", "if h.key.is_empty()", "another id in the record"),
    (H, "if decoy || unlocked == 0", "if unlocked == 0", "help in the second vault"),
    (H, "if h.id == 0 || h.run != run { fail no(t) }", "if h.id == 0 { fail no(t) }", "another run's message"),
    (H, "if a.run.is_empty() { o.bytes(\"challenge\"", "if false { o.bytes(\"challenge\"", "no challenge after a scan"),
    (H, "std.bytes.eq(e.pin[0..65], new.pin[0..65])", "std.bytes.eq(e.pin, new.pin)", "the same device in the records"),
    (W, "if !p.helping.is_empty() && !p.has_number(p.helping[0].id, p.helping[0].pin) {", "if false {", "a watch added again keeps its old number"),
    (W, "if !p.helping.is_empty() && !p.has_number(p.helping[0].id, p.helping[0].pin) {", "if !p.helping.is_empty() && !(p.known[p.known.len() - 1].id == p.helping[0].id) {", "two records of one watch take turns"),
    # Seen by freed.c alone.
    (W, "{ let x = it; x.mine.zeroize() } }\nfn Phone.no_code", "{ let x = it; let _ = x.id } }\nfn Phone.no_code", "a code's piece is not wiped"),
    (W, "    let v = out.view_of().to_vec()\n    out.zeroize()\n", "    let v = out.view_of().to_vec()\n", "the pieces' text is not wiped"),
    (W, "{ a.seed.zeroize(); a.vault.entries.zeroize() }", "{ a.vault.entries.zeroize() }", "the seed is not wiped"),
    (W, "{ a.seed.zeroize(); a.vault.entries.zeroize() }", "{ a.seed.zeroize() }", "the entries are not wiped"),
    (W, "else { v.entries.zeroize(); return .None }", "else { return .None }", "the entries are not wiped when no id is left"),
    (H, "pub fn Asking.wipe(mut a: Asking) { a.seed.zeroize() }", "pub fn Asking.wipe(mut a: Asking) { a.ready = false }", "the asker's seed is not wiped"),
    (W, "{ u.mine.zeroize() }", "{ u.id = 0 }", "this device's partial is not wiped"),
    (W, "    defer both.zeroize()\n", "", "the two partials are not wiped"),
    # For the search of the stack.
    (W, "    if move whole is .Some(t) { p.stop_code(); p.news.push(.Code { frame: move t, id, name }) } else { p.no_code() }\n}",
        "    if move whole is .Some(t) { left(t); p.stop_code(); p.news.push(.Code { frame: move t, id, name }) } else { p.no_code() }\n}\n@inline(never) fn left(t: [u8]) { let a: [u8; 4096] = [0; 4096]; for i in 0..64 { if i < t.len() { a[i] = t[i] } }; let at: u64 = t.len(); let _ = a[at.black_box() % 4096].black_box() }", "a code is left 4 KB down the stack"),
]
def one(n):
    f, old, new, what = ALL[n]; d = root / f"target/watch-phone-broken/{n}"
    shutil.rmtree(d, ignore_errors=True); shutil.copytree(base / "with", d)
    s = (d / f).read_text()
    if s.count(old) != 1: return False, f"NOT MADE {what}: the place is there {s.count(old)} times"
    (d / f).write_text(s.replace(old, new))
    r = subprocess.run([str(root / "mac/blood-ffi/build.sh"), "--with", str(d), "-o", str(d / "lib")], capture_output=True, text=True)
    if r.returncode: return False, f"NOT MADE {what}: {(r.stdout + r.stderr)[-400:]}"
    subprocess.run(["sh", str(here / "shared.sh"), str(d / "lib")], check=True)
    try:
        r = subprocess.run([str(base / ".build/release/WristRust"), "2"], capture_output=True, text=True, timeout=180, env=dict(os.environ, LD_LIBRARY_PATH=str(d / "lib/so"), LD_PRELOAD=str(base / "freed.so")))
        wrong, code = [l for l in r.stdout.splitlines() if l.startswith("WRONG")], r.returncode
    except subprocess.TimeoutExpired: wrong, code = ["it hung"], 1
    shutil.rmtree(d, ignore_errors=True)
    return code != 0, f"{'caught' if code else 'NOT CAUGHT'}  {what}: {len(wrong)} wrong; {wrong[0][:110] if wrong else 'stopped' if code else ''}"
if __name__ == "__main__":
    lo, hi = (int(x) for x in (sys.argv[1:] + ["0", "999"][len(sys.argv) - 1:])[:2])
    todo = range(lo, min(hi, len(ALL) - 1) + 1); good = 0
    with ThreadPoolExecutor(int(os.environ.get("JOBS", "2"))) as pool:
        for ok, said in pool.map(one, todo): good += ok; print(said, flush=True)
    print(f"{good} of {len(todo)} caught"); sys.exit(good != len(todo))
