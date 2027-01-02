#!/usr/bin/env python3
"""put.py CHECKOUT      the watch app of a checkout of vultisig/vulti at v26.9 shows its phone's ask while it is closed (decision 114). After watch/project.py and before
words-watch-local.py --apply; changes text only, and stops when a place is not as it knows it.

NOT IN ANY BUILD YET: which road wakes a real watch is not known (watch/notice-probe). This is for a transfer, an ordinary one or a complication's; the latter needs a complication besides.

What the iPhone sends, by WCSession.transferUserInfo or transferCurrentComplicationUserInfo, and nothing else:
    {"t": "asks", "id": <a new random text, at most 64 bytes>, "for": "unlock" | "code", "at": <seconds since 1970>}      a person asks here, and the watch app is not reachable
    {"t": "over", "id": <the same>}                                                                                       it is answered, cancelled or given up
It holds its ask for 30 s (PhoneAsk.holds) and asks over the sealed session once the watch app says that it is in front, as it does today.

No file is added, so neither project needs to hear of one: the two parts go to the end of VultiWatchApp.swift."""
import json, sys
from pathlib import Path
here = Path(__file__).resolve().parent
die = lambda s: sys.exit(f"notice: {s}")
if len(sys.argv) != 2: sys.exit(__doc__)
at = Path(sys.argv[1]); watch = at / "apple/Watch"
app, model = (watch / f for f in ("VultiWatchApp.swift", "WatchModel.swift"))
if "PhoneAsk" in app.read_text(): die("this checkout has it already")


def change(f, pairs):
    t = f.read_text()
    for a, b in pairs:
        if t.count(a) != 1: die(f"{f.name}: {t.count(a)} places, not one: {a.strip()[:70]!r}")
        t = t.replace(a, b)
    return t


new = {
    app: change(app, [("import WatchKit\n", "import UserNotifications\nimport WatchConnectivity\nimport WatchKit\n"),
                      ("    @StateObject private var model = WatchModel()\n", "    @WKApplicationDelegateAdaptor(Called.self) private var called\n    @StateObject private var model = WatchModel.one\n")])
         + (here / "PhoneAsk.swift").read_text() + (here / "Called.swift").read_text(),
    model: change(model, [
        ("    @Published private(set) var helps: [Helps] = []\n", "    /// One for the app, with its window or without.\n    static let one = WatchModel()\n\n    @Published private(set) var helps: [Helps] = []\n"),
        # Woken without its window it reads no share and opens no session: an offer finds no identity (`offered` in CosignWatch.swift ends there; one that is under way
        # has taken its own), and only what is in front looks at the shares, or is just leaving it. Both stand where every later caller passes.
        ("identity: { identity.value }, store: store", "identity: { front.value ? identity.value : nil }, store: store"),
        ("    private func refresh() {\n", "    private func refresh(leaving: Bool = false) {\n        guard front.value || leaving else { connected = engine.connected; return }\n"),
        ("        front.value = p != .background\n", "        let was = front.value\n        front.value = p != .background\n"),
        ("            engine.close()\n            refresh()\n", "            engine.close()\n            refresh(leaving: was)\n"),
        ("        if now != helps { helps = now }\n", "        if now != helps { helps = now }\n        if front.value { Called.helping(now.map(\\.phone)) }\n")]),
}
words = json.loads((here / "words.json").read_text()); lists = at / "i18n/words"
if {f.stem for f in lists.glob("*.json")} != {"en", *words}: die("the languages are not those of words.json")
for f in sorted(lists.glob("*.json")):
    t = f.read_text(); w = json.loads(t); texts = {k: k for k in next(iter(words.values()))} if f.stem == "en" else words[f.stem]
    write = lambda w: json.dumps(w, ensure_ascii=False, indent=1) + "\n"
    if write(w) != t: die(f"{f.name} is not written as the app's tool writes it")
    if set(texts) & set(w): die(f"{f.name} has one of the texts already")
    new[f] = write(w | texts)
for f, t in new.items(): f.write_text(t)
print(f"notice: the watch app shows its phone's ask; {len(words) + 1} languages, {len(texts)} texts each")
