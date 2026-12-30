#!/usr/bin/env python3
"""Whether the tests that search the memory see a copy that is left: each takes one wipe out of a copy of the app, and its test has to fail. Linux.
  limits_broken.py FOLDER [NAME ...]      FOLDER: made by blood/ui_app/workspace.sh, for this alone. About a minute for each.
Ends with 1 if one passes that should not, or if the app as it is does not pass."""
import os, subprocess, sys
from pathlib import Path
ws = Path(sys.argv[1]).resolve() / "app"
JOIN, TITLE, NOTE, WIFI, DECOY, WIPES = "leave no copy in memory", "on the stack either", "leaves none of its text in memory", "nothing of the password stays in memory", "leaves no copy of a password in memory", "leaves nothing of what it was given"
LEFT = [("core/session.blood", "for e in mut all { wipe_entry(mut e) }; mac.wire.wipe_all(mut all)", "all.clear()")]
B = {  # name: (test, [(file, what is there, what is put there)])
    "the page's title is made of the whole item": (TITLE, [("core/listing.blood", "    let own = vault.text.trim(it.title)\n    if !own.is_empty() { return own.to_owned() }\n", "    let b = std.bytes.Bytes.with_capacity(mac.wire.room_of_item(it))\n"
        "    defer b.zeroize()\n    mac.wire.put_item(mut b, it)\n    return try { let v = app.call.plain(1024, |mut out| mac.items.vb_mac_item_title(b, mut out))?; std.text.from_utf8_slice(v)? } catch { _ => \"\" }\n"
        "}\nfn title_as_it_is(it: vault.entry.Item) -> str {\n")]),
    "the stack that made the code is left": (JOIN, [("core/qr.blood", "    unlock.cover_stack()\n", ""), ("screens/items.blood", "    let q = wifi_modules(it)\n    unlock.cover_stack()\n", "    let q = wifi_modules(it)\n")]),
    "the item that was saved is left": (JOIN, [("work_items.blood", "is .Some(x) { let y = move x; std.text.zeroize(mut y) }", "is .Some(x) { let y = move x; let _ = y.len() }")]),
    "the record that the save replaced is left": (JOIN, [("vault/session.blood", "    if staying == u.kept.len() { return }\n", "    if staying <= u.kept.len() { return }\n")]),
    "the entries are left, after the decoy": (DECOY, LEFT),
    "the text of an open note is left": (NOTE, [("screens/d_note.blood", "if n.text is .Some(t) { t.close() }; ", "")]),
    "the records that the session has read are left": (NOTE, [("vault/session.blood", "    for k in mut u.kept { zeroize_entry(mut k.entry) }\n", "")]),
    "the form is left": (WIFI, [("state.blood", "    for t in mut s.typed { t.wipe() }\n", "")]),
    "what was scanned is left": (WIFI, [("screens/scan.blood", "item: .Some(move it) }; e.wipe() }", "item: .Some(move it) }; let _ = e.id.len() }")]),
    "a field of what was found is left": (WIPES, [("core/quick.blood", "    for p in mut f.fields { std.text.zeroize(mut p.1) }\n", "")]),
}
def run(test):
    r = subprocess.run(["blood", "test", "app", "-k", test, "--engine", "native", "--timeout", "120"], cwd=ws.parent, env={**os.environ, "BLOOD_NO_VERDICT_CACHE": "1"}, capture_output=True, text=True)
    t = r.stdout + r.stderr; last = [l for l in t.splitlines() if "picked=" in l]
    if not last or "refused=0" not in last[-1] or "skipped=0" not in last[-1] or "executed=1 " not in last[-1]: sys.exit("nothing was learned:\n" + t[-1500:])
    return "failed=0" in last[-1]
bad = 0; names = sys.argv[2:] or list(B)
for t in dict.fromkeys(B[n][0] for n in names):
    if not run(t): bad = 1; print(f"FAIL  as it is: {t}", flush=True)
for n in names:
    test, changes = B[n]; old = {f: (ws / f).read_text() for f, _, _ in changes}
    try:
        for f, a, b in changes:
            if old[f].count(a) != 1: sys.exit(f"{n}: {f} is not as expected")
            (ws / f).write_text((ws / f).read_text().replace(a, b))
        red = not run(test)
    finally:
        for f, t in old.items(): (ws / f).write_text(t)
    bad |= not red; print(("ok    red: " if red else "FAIL  still green: ") + n, flush=True)
sys.exit(bad)
