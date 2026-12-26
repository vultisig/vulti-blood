#!/usr/bin/env python3
"""The app's own rules beside the Blood's: swift.py VULTI [BLOOD_TOOL]   (VULTI: a clone of vultisig/vulti that has COMMIT)

There is no Swift here, so this does not run the app's code. It takes the lines of startTailcatServer out of Tailcat.swift as they
are at COMMIT and turns them into Python by the table below: a line that is not in the table, or a line of the table that is not
there, ends it. So the conditions, their order and what follows are the Swift's; what each step does (measure, start) is made up
here, from a case. Every case then goes through the Blood (`tailcat-tool policy`), and what was done, in order, has to be the same.
Without BLOOD_TOOL only the Swift's side is run. Not covered so: relayMs and nearestRelay themselves (READ, and live in nearest.py)."""
import itertools, re, subprocess, sys, tempfile

COMMIT, FILE = "3f6bfc16", "apple/Shared/Core/Tailcat.swift"
LINES = [  # the Swift, and the Python for it; None: left out
    ('guard !disabled, let id = identity() else { return nil }', 'id = w.identity()'),
    ('if let region = id["region"], (id["region_map"] as? String) == Tailcat.relayMapURL {', 'if (region := id.get("region")) is not None and id.get("region_map") == relayMapURL:'),
    ('let ms = await Tailcat.relayMs(region)', 'ms = w.relayMs(region)'),
    ('if let ms, ms > Tailcat.slowRelayMs {', 'if ms is not None and ms > slowRelayMs:'),
    ('if let (near, nearMs) = await Tailcat.nearestRelay(), nearMs * 3 < ms * 2,', 'if (n := w.nearestRelay()) is not None and n[1] * 3 < ms * 2 and \\'),
    ('(near["RegionID"] as? Int) != ((region as? JSON)?["RegionID"] as? Int) {', '        n[0].get("RegionID") != region.get("RegionID"):'),
    ('Log.net("tailcat: kept relay is slow (\\(ms) ms); the nearest takes \\(nearMs) ms")', 'pass'),
    ('if let a = await startOnce(id, region: near, keep: true) { return a }', 'if (a := w.startOnce(id, region=n[0], keep=True)) is not None: return a'),
    ('} else {', 'else:'),
    ('Log.net("tailcat: kept relay is slow (\\(ms) ms); none much nearer")', 'pass'),
    ('}', ''),
    ('}', ''),
    ('if let a = await startOnce(id, region: region) { return a }', 'if (a := w.startOnce(id, region=region)) is not None: return a'),
    ('Log.net("tailcat: kept region failed; choosing again")', 'pass'),
    ('}', ''),
    ('if let (near, ms) = await Tailcat.nearestRelay() {', 'if (n := w.nearestRelay()) is not None:'),
    ('Log.net("tailcat: nearest relay takes \\(ms) ms")', 'pass'),
    ('if let a = await startOnce(id, region: near, keep: true) { return a }', 'if (a := w.startOnce(id, region=n[0], keep=True)) is not None: return a'),
    ('}', ''),
    ('return await startOnce(id, region: nil)', 'return w.startOnce(id, region=None)'),
]


def source():
    s = subprocess.run(["git", "-C", sys.argv[1], "show", f"{COMMIT}:{FILE}"], capture_output=True, text=True, check=True).stdout
    slow = int(re.search(r"^    static let slowRelayMs = (\d+)$", s, re.M)[1])
    s = s[s.index("    private func startTailcatServer() async -> String? {\n        #if canImport(CTailcat)\n"):]
    s = s[s.index("(CTailcat)\n") + 11:s.index("\n        #else")]
    out = ["def swift(w, relayMapURL, slowRelayMs):"]
    table = iter(LINES)
    for l in s.split("\n"):
        if not l.strip() or l.strip().startswith("//"):
            continue
        want, py = next(table, (None, None))
        assert l.strip() == want, f"the Swift is not what this was written for:\n  {l.strip()}\n  {want}"
        # Python's blocks are the Swift's indentation.
        if py:
            out.append(l[:len(l) - len(l.lstrip())][4:] + py)
    assert next(table, None) is None, "the Swift is shorter"
    space = {}
    exec("\n".join(out), space)
    return space["swift"], slow


class World:
    def __init__(self, kept, kept_ms, near, fails):
        self.kept, self.kept_ms, self.near, self.fails, self.did = kept, kept_ms, near, fails, []

    def identity(self):
        return {"none": {}, "same": {"region": {"RegionID": 301}, "region_map": "M"}, "nameless": {"region": {}, "region_map": "M"}, "other": {"region": {"RegionID": 301}, "region_map": "O"}, "no map": {"region": {"RegionID": 301}}}[self.kept]

    def relayMs(self, region):
        self.did.append("kept?")
        return self.kept_ms

    def nearestRelay(self):
        self.did.append("all?")
        if self.near is None:
            return None
        i, ms = self.near
        return ({} if i is None else {"RegionID": i}, ms)

    def startOnce(self, id, region, keep=False):
        # What it is given tells which it is: the kept one comes without `keep`.
        pick = "any" if region is None else "near" if keep else "kept"
        self.did.append("start " + pick)
        return None if pick[0] in self.fails else pick


def cases():
    around = {0, 1, 133, 134, 199, 200, 201, 202, 299, 300, 301, 302, 303, 450, 1000, 4000, 12000}
    for kept, fails in itertools.product(("none", "same", "nameless", "other", "no map"), ("", "k", "n", "a", "kn", "ka", "na", "kna")):
        for kept_ms in [None, *sorted(around)]:
            t = (kept_ms or 0) * 2 // 3
            for ms in [None, *sorted({0, 1, 199, 200, 201, 5000, kept_ms or 0} | {max(0, t + d) for d in (-2, -1, 0, 1, 2)})]:
                for i in ((None, 301, 302) if ms is not None else (302,)):
                    yield kept, kept_ms, None if ms is None else (i, ms), fails


swift, slow = source()
rows, wants, words = [], [], {}
for kept, kept_ms, near, fails in cases():
    w = World(kept, kept_ms, near, fails)
    got = swift(w, "M", slow)
    # How it ended, by what was done: the app itself has no word for it.
    end = "= none" if got is None else "= kept" if got == "kept" else "= fell back" if "start kept" in w.did else "= switched" if w.did[0] == "kept?" else "= chosen"
    words[end] = words.get(end, 0) + 1
    g = lambda x: "-" if x is None else str(x)
    rows.append(f"{int(kept in ('same', 'nameless'))} {'301' if kept != 'nameless' else '-'} {g(kept_ms)} {'- -' if near is None else f'{near[1]} {g(near[0])}'} {fails or '-'}")
    wants.append(", ".join(w.did + [end]))
print(f"{len(LINES)} lines of the Swift at {COMMIT}, slow over {slow} ms; {len(rows)} cases: {words}")
if len(sys.argv) > 2:
    with tempfile.NamedTemporaryFile("w", suffix=".txt") as f:
        f.write("\n".join(rows) + "\n")
        f.flush()
        out = subprocess.run([sys.argv[2], "policy", f.name], capture_output=True, text=True, timeout=100)
    lines = out.stdout.splitlines()
    wrong = [(r, a, b) for r, a, b in zip(rows, wants, lines) if a != b]
    for r in wrong[:5]:
        print("DIFFERENT", *r, sep="\n  ")
    good = out.returncode == 0 and len(lines) == len(rows) and not wrong
    print(f"Blood: {len(rows) - len(wrong) if len(lines) == len(rows) else len(lines)} of {len(rows)} the same" + ("" if good else f"  FAILED {out.stderr[-300:]}"))
    sys.exit(not good)
