#!/usr/bin/env python3
# Can the harness fail? Builds deliberately broken copies of blood/actlog in a
# scratch folder (never in the repo) and runs the test that should catch each.
#   python3 -I harness/actlog/broken.py <scratch folder> [name ...]
# A copy that is NOT caught, or an edit that no longer applies, is an error.
import os, re, shutil, subprocess, sys
root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
A, B = "activity.blood", "backup.blood"
# name: (file, from, to, test file, test)
BROKEN = {
    "ids-descending": (A, "same.sort_by { (x: Key, y: Key) -> std.Ordering => by_id(x, y, events) }", "same.sort_by { (x: Key, y: Key) -> std.Ordering => by_id(y, x, events) }", "activity", "logs"),
    "last-of-one-id-stays": (A, "match by_id(a, b, events) { .Equal => a.i.cmp(b.i)", "match by_id(a, b, events) { .Equal => b.i.cmp(a.i)", "activity", "logs"),
    "last-of-the-same-stays": (A, "match by_rest(events[a.i], events[b.i]) { .Equal => a.i.cmp(b.i)", "match by_rest(events[a.i], events[b.i]) { .Equal => b.i.cmp(a.i)", "activity", "logs"),
    "same-but-for-the-count": (A, "    if a.count != b.count { return a.count.cmp(b.count) }\n", "", "activity", "logs"),
    "id-by-eight-bytes": (A, "    std.text.cmp(events[a.i].id, events[b.i].id)\n", "    std.Ordering.Equal\n", "activity", "logs"),
    "ahead-comes-first": (A, "    put_shown(mut out, mut keys, early, n, events)\n    put_shown(mut out, mut keys, 0, early, events)\n", "    put_shown(mut out, mut keys, 0, n, events)\n", "activity", "logs"),
    "late-control-characters-stay": (A, " || (c == 0xC2 && b[at + 1] < 0xA0)", "", "activity", "logs"),
    "delete-is-plain": (A, "{ w | (w + 0x0101010101010101) | (w - 0x2020202020202020) }", "{ w | (w - 0x2020202020202020) }", "activity", "logs"),
    "ring-stands-still": (A, "    x.first = (x.first + 1) % BOX_CELLS\n", "", "boxes", "set_decoy_and_record"),
    "ring-one-short": (A, "    x.first = (x.first + 1) % BOX_CELLS\n", "    x.first = (x.first + 1) % (BOX_CELLS - 1)\n", "boxes", "many_records"),
    "half-of-the-ring": (A, "(x.first + cell) % BOX_CELLS", "cell % BOX_CELLS", "boxes", "many_records"),
    "one-mark-not-looked-at": (A, "    for i in 0..MARKS {\n        let at = i * 32\n", "    for i in 1..MARKS {\n        let at = i * 32\n", "boxes", "set_decoy_and_record"),
    "filler-without-salt": (A, "    keyed.update(x.salt())\n", "", "boxes", "set_decoy_and_record"),
    "a-day-less-a-second": (A, "const AHEAD: u64 = 86400", "const AHEAD: u64 = 86399", "activity", "logs"),
    "one-space-short": (A, "0..RECORD_SIZE - m {", "1..RECORD_SIZE - m {", "activity", "logs"),
    "clip-goes-on": (A, "if kept + n > max { break }", "if kept + n > max {\n                put_piece(mut out, b[from..at])\n                from = at + n\n                at = from\n                continue\n            }", "activity", "logs"),
    "row-not-clipped": (A, "{ rows(json, true) }", "{ rows(json, false) }", "activity", "damaged_records"),
    "plus-refused": (A, "d[at] == '+' { at = at + 1 }", "d[at] == '+' { return .None }", "activity", "damaged_records"),
    "first-record-kept": (A, "let _ = try { std.Vec.replace(mut out, place[d].to_u64(), move r)? } catch { std.NotFound { .. } => continue }", "continue", "activity", "vaults"),
    "date-not-past-old": (A, "std.u64.saturating_add(at, 1)", "at", "activity", "vaults"),
    "copy-label": (A, 'copy_tag(key, "b", a)', 'copy_tag(key, "a", a)', "activity", "decoys"),
    "box-event-comes-back": (A, " || k == DEVICE_ADDED\n}", "\n}", "activity", "decoys"),
    "marks-after-dedupe": (A, "if taken == MARKS { break }", "if marks.len() == MARKS * 32 { break }", "boxes", "set_decoy_and_record"),
    "mark-by-host": (A, "let site = site_key(l.site)", "let site = folded(l.site)", "boxes", "set_decoy_and_record"),
    "name-not-halved": (A, "        e.name = clip(e.name, e.name.len() / 2)\n", "        if e.site.is_empty() { e.name = clip(e.name, e.name.len() / 2) }\n", "boxes", "set_decoy_and_record"),
    "in-decoy-kept": (A, "    e.in_decoy = false\n", "", "boxes", "opened_boxes"),
    "aad-without-version": (B, "    out.push_u32_be(VERSION)\n    out.push_bytes(public)\n    out\n", "    out.push_bytes(public)\n    out\n", "backup", "round_trips"),
    "empty-batches-written": (B, "if !l.batches.is_empty() {", "if true {", "backup", "round_trips"),
    "small-hex-key": (B, "put_hex(mut out, p.b, true)", "put_hex(mut out, p.b, false)", "backup", "round_trips"),
    "blob-twice": (B, " || seen.contains(b.id) {", " {", "backup", "round_trips"),
    "blobs-before-keys": (B, "    if !theirs.same_keys(vault) { fail .OtherVault }\n    check_blobs(backup.blobs)?\n",
                          "    check_blobs(backup.blobs)?\n    if !theirs.same_keys(vault) { fail .OtherVault }\n", "backup", "damaged_headers"),
    "utf8-always-checked": (B, "Doc.parse(json,", "Doc.parse_text(json,", "backup", "damaged_publics"),
    "compressed-key-refused": (B, "if !whole && !short {", "if !whole {", "backup", "damaged_publics"),
    "left-over-taken": (B, "    if at != rest.len() { fail .NotBackup }\n", "", "backup", "files"),
    "head-one-short": (B, "if len < 64 || len >", "if len < 63 || len >", "backup", "files"),
}
scratch, names = os.path.abspath(sys.argv[1]), sys.argv[2:] or list(BROKEN)
assert not (scratch + "/").startswith(root + "/"), "not in the repo"
bad = 0
for name in names:
    file, old, new, tests, test = BROKEN[name]
    pkg, out = f"{scratch}/{name}/actlog", f"{scratch}/{name}/out"
    shutil.rmtree(f"{scratch}/{name}", ignore_errors=True)
    shutil.copytree(f"{root}/blood/actlog", pkg, ignore=shutil.ignore_patterns(".blood"))
    text = open(f"{pkg}/{file}").read()
    assert text.count(old) == 1, f"{name}: the text to break is there {text.count(old)} times"
    open(f"{pkg}/{file}", "w").write(text.replace(old, new))
    env = dict(os.environ, VA_PKG=pkg, VA_OUT=out, VA_BLOOD_LIB_DIR=out)
    b = subprocess.run([f"{root}/harness/actlog/build-blood.sh"], env=env, capture_output=True, text=True)
    if b.returncode:
        print(f"{name}: DOES NOT BUILD\n{b.stdout[-1500:]}{b.stderr[-1500:]}", flush=True)
        bad = 1
        continue
    env.setdefault("VA_PERCENT", "25" if test == "many_records" else "5")
    r = subprocess.run(["cargo", "test", "--offline", "--profile", "diff", "--test", tests, test, "--", "--exact", "--nocapture"],
                       cwd=f"{root}/harness/actlog", env=env, capture_output=True, text=True)
    m = re.search(r"cases=(\d+) compared=(\d+) mismatches=(\d+)", r.stdout)
    caught = r.returncode != 0 and m and int(m[3]) > 0
    bad |= not caught
    print(f"{name}: {'caught' if caught else 'NOT CAUGHT'} by {test}: " + (f"{m[3]} mismatches, {m[1]} cases" if m else r.stderr[-800:]), flush=True)
    shutil.rmtree(f"{scratch}/{name}", ignore_errors=True)
sys.exit(bad)
