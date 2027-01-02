#!/usr/bin/env python3
"""put.py CHECKOUT      the watch app's first page asks for what it lacks until it has it or the person says [Not now]: "Allow notifications", and "Add as complication" in an app that has
the complication in it. Every page gets a button out of it. After watch/notice/put.py and before words-watch-local.py --apply; changes text only, and stops when a place is not as it knows it."""
import json, sys
from pathlib import Path
here = Path(__file__).resolve().parent
die = lambda s: sys.exit(f"face: {s}")
if len(sys.argv) != 2: sys.exit(__doc__)
at = Path(sys.argv[1]); home = at / "apple/Watch/WatchHome.swift"; t = home.read_text()
if "Nudge" in t: die("this checkout has it already")
for a, b in (
    ("import SwiftUI\n", "import SwiftUI\nimport UserNotifications\nimport WidgetKit\n"),
    ("    @State private var stopping = false\n", "    @State private var stopping = false\n    @StateObject private var nudge = Nudge()\n    @Environment(\\.scenePhase) private var phase\n"),
    # Every page has a button out of it. An adding goes on behind a closed page, and says how it ended.
    ("            Middle { ProgressView().tint(gold).fixedSize() }\n", """            Middle {
                ProgressView().tint(gold).fixedSize()
                Pill(text: tr("Close"), strong: false) { model.joining = nil }
            }
"""),
    ('            Middle { Sign("xmark.circle.fill", .red); Line(why) }\n', """            Middle {
                Sign("xmark.circle.fill", .red, 30); Line(why)
                Pill(text: tr("Close"), strong: false) { model.joining = nil }
            }
"""),
    ("                home\n            }\n", """                Group {
                    switch model.helps.isEmpty ? nil : nudge.page {
                    case .notices: HowTo(text: tr("On your iPhone: Watch app, Notifications, Vulti"), no: { nudge.end(.notices) }) { nudge.page = nil }
                    case .face: HowTo(text: tr("Hold the watch face, tap Edit, swipe to Complications and choose Vulti"), no: { nudge.end(.face) }) { nudge.end(.face) }
                    case nil: home
                    }
                }
                .task(id: phase) { while phase == .active, !Task.isCancelled { nudge.look(model); try? await Task.sleep(for: .seconds(2)) } }
                .onChange(of: phase) { _, now in if now == .background { nudge.page = nil } }
            }
"""),
    ('                Sign(model.ready ? "checkmark.shield.fill" : "shield", model.ready ? gold : .secondary)', '                if nudge.lacks(model) == nil { Sign(model.ready ? "checkmark.shield.fill" : "shield", model.ready ? gold : .secondary) }'),
    ('            if model.silent { Text(tr("Notifications are off")).font(.system(size: 10)).foregroundStyle(.secondary) }\n            Text(Self.version)', """            if let offer = nudge.lacks(model) {
                Pill(text: offer == .notices ? tr("Allow notifications") : tr("Add as complication"), strong: true) { nudge.open(offer, model) }
                Pill(text: tr("Not now"), strong: false) { nudge.end(offer) }
            } else {
            Text(Self.version)"""),
    ('                .accessibilityLabel(tr("Version {0}", Self.version))\n        }\n', """                .accessibilityLabel(tr("Version {0}", Self.version))
            }
        }
"""),
    ("    let color: Color\n    init(_ name: String, _ color: Color) { self.name = name; self.color = color }\n    var body: some View { Image(systemName: name).font(.system(size: 44))",
     "    let color: Color, size: CGFloat\n    init(_ name: String, _ color: Color, _ size: CGFloat = 44) { self.name = name; self.color = color; self.size = size }\n    var body: some View { Image(systemName: name).font(.system(size: size))"),
):
    if t.count(a) != 1: die(f"WatchHome.swift: {t.count(a)} places, not one: {a.strip()[:70]!r}")
    t = t.replace(a, b)
new = {home: t + (here / "Nudge.swift").read_text()}
words = json.loads((here / "words.json").read_text()); lists = at / "i18n/words"
if {f.stem for f in lists.glob("*.json")} != {"en", *words}: die("the languages are not those of words.json")
for f in sorted(lists.glob("*.json")):
    s = f.read_text(); w = json.loads(s); texts = {k: k for k in next(iter(words.values()))} if f.stem == "en" else words[f.stem]
    write = lambda w: json.dumps(w, ensure_ascii=False, indent=1) + "\n"
    if write(w) != s: die(f"{f.name} is not written as the app's tool writes it")
    if set(texts) & set(w): die(f"{f.name} has one of the texts already: {set(texts) & set(w)}")
    new[f] = write(w | texts)
for f, s in new.items(): f.write_text(s)
print(f"face: the watch's first page asks for notices and the complication; {len(words) + 1} languages, {len(texts)} texts each")
