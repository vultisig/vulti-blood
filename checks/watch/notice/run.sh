#!/bin/sh
# run.sh VULTI [broken]      the watch's notice (watch/notice) without a watch. VULTI: a checkout of vultisig/vulti at v26.9, only read. On the PATH: Swift 6.4, Python 3.
# 1. put.py goes onto that checkout, after project.py in both its forms, once and not twice; the word lists of the watch find its texts. 2. Its own Swift, with stand-ins
# for Apple's parts, does what it should (main.swift, model/main.swift). `broken`: the broken copies below, each has to be caught. That the whole app compiles, that a transfer wakes a
# watch and that the system shows the notice, only a Mac and a watch say.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../../..; vulti=$(cd "${1:?a checkout of vultisig/vulti at v26.9}" && pwd); n=$root/watch/notice
d=$(mktemp -d "${TMPDIR:-/tmp}/notice.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
for how in "--rust" "--floor 10.4"; do
    w="$d/co"; rm -rf "$w"; mkdir "$w"; for f in apple i18n bindings; do cp -R "$vulti/$f" "$w/"; done
    python3 "$root/watch/project.py" "$w" $how > /dev/null; python3 "$n/put.py" "$w"
    mkdir -p "$w/bindings/blood"; cp "$root/mac/swift/DropIn/vulti_ffi.swift" "$w/bindings/blood/"
    if python3 "$n/put.py" "$w" > /dev/null 2>&1; then echo "WRONG: put twice"; exit 1; fi
    for f in "$w"/apple/Watch/*.swift; do swiftc -frontend -parse -swift-version 5 "$f"; done
    python3 "$root/watch/words-watch-local.py" "$w" -o "$d/words" > "$d/said" 2>&1 || { tail -5 "$d/said"; exit 1; }
    for l in "$d"/words/words/*.json; do grep -q "is asking to unlock" "$l" && grep -q "is asking for a code" "$l" && grep -q "Request ended. Open Vulti again" "$l" || { echo "WRONG: $l lacks a text"; exit 1; }; done; rm -rf "$d/words"
done
build() { # the folder with the two files -> $d/run
    { echo 'import Foundation'; cat "$1/PhoneAsk.swift"; grep -v '^    @objc(' "$1/Called.swift"; } > "$d/Notice.swift"
    swiftc -swift-version 5 -parse-as-library -module-name N -emit-module -emit-module-path "$d/N.swiftmodule" "$d/Notice.swift" "$here/System.swift" "$here/StandIns.swift" > /dev/null 2>&1 || :
    swiftc -swift-version 5 "$d/Notice.swift" "$here/System.swift" "$here/StandIns.swift" "$here/main.swift" -o "$d/run" 2> "$d/errors" || { grep error "$d/errors" | head -12; return 1; }
}
# WatchModel.swift, and what its guard stands on: an offer without an identity ends before the store is asked.
model() { # a WatchModel.swift -> $d/model
    { echo 'import Foundation'; grep -vE '^import (LocalAuthentication|SwiftUI|WatchKit)$' "$1"; } > "$d/WatchModel.swift"
    { echo 'import Foundation'; cat "$n/PhoneAsk.swift"; } > "$d/Ask.swift"
    swiftc -swift-version 5 "$d/Ask.swift" "$d/WatchModel.swift" "$here/Screen.swift" "$here/ModelStandIns.swift" "$here/model/main.swift" -o "$d/model" 2> "$d/errors" || { grep error "$d/errors" | head -12; return 1; }
}
python3 - "$vulti/apple/Shared/Core/CosignWatch.swift" <<'P'
import re, sys
body = re.search(r"func offered\(.*?\n    \}\n", open(sys.argv[1]).read(), re.S)[0]; i, j = body.index("let identity = identity() else { return }"), body.index("await serve(")
if i > j or "store" in body[:j]: sys.exit("WRONG: an offer asks the store before the identity")
P
M="$d/co/apple/Watch/WatchModel.swift"
build "$n" && "$d/run"; model "$M" && "$d/model"
[ "${2:-}" = broken ] || exit 0
k=0 all=0
while IFS='~' read -r what file a b; do
    all=$((all + 1)); rm -rf "$d/b"; cp -R "$n" "$d/b"
    A=$a B=$b python3 - "$d/b/$file" <<'P'
import os, sys
t = open(sys.argv[1]).read(); a, b = os.environ["A"].replace("\\n", "\n"), os.environ["B"]
if t.count(a) != 1: sys.exit(f"broken: {a!r} is there {t.count(a)} times")
open(sys.argv[1], "w").write(t.replace(a, b))
P
    if ! build "$d/b"; then echo "NOT BUILT: $what"; elif "$d/run" > "$d/said" 2>&1; then echo "MISSED: $what"; else k=$((k + 1)); echo "caught: $what: $(grep -m1 WRONG "$d/said" | cut -c1-110)"; fi
done <<'B'
an old ask is shown~PhoneAsk.swift~now - at <= holds, ~
an ask from the future~PhoneAsk.swift~, at - now <= 5~
any length of number~PhoneAsk.swift~(1...64).contains($0.utf8.count)~true
in front too~Called.swift~WKApplication.shared().applicationState != .active, ~
the notices pile up~Called.swift~            Self.clear({ $0 != ask.id }) {~            Self.clear({ _ in false }) {
the new one does not wait for the old one to go~Called.swift~            center.getDeliveredNotifications { _ in then() }~            then()
one on its way is not taken back~Called.swift~            if !soon.isEmpty { center.removePendingNotificationRequests(withIdentifiers: soon) }~            _ = soon
a task is held as long as the link says~Called.swift~if let i = tasks.firstIndex(where: { $0 === w }) { tasks.remove(at: i).setTaskCompletedWithSnapshot(false) } }~}
a notice stays after its end~Called.swift~        clear({ _ in true }, then: then)~        then()
a notice goes at any wake~Called.swift~if let at = r?["at"] as? Double, let end = r?["end"] as? Double, at <= now, now < end - 1 { then(); return }~_ = (r, now)
a notice goes after forty seconds~PhoneAsk.swift~self == .unlock ? 120 : 40~40
the way of the ask is given to it once more~PhoneAsk.swift~thing.stands - max(0, now - at)~thing.stands
an end takes all away~Called.swift~            Self.clear { $0 == over }~            Self.clear { _ in true }
the task goes back before the notice is given~Called.swift~guard giving == 0, ~guard 
the task is kept~Called.swift~all.forEach { $0.setTaskCompletedWithSnapshot(false) }~
the link's later quiet is not heard~Called.swift~Called.one?.finish() } }~_ = 0 } }
without its window there is no link~Called.swift~        _ = WatchModel.one~
no end to the notices~Called.swift~, may() {~ {
the count is forgotten~Called.swift~return p.takes(Date().timeIntervalSince1970) }~var q = PhoneAsk.Pace(); _ = p; return q.takes(Date().timeIntervalSince1970) }
a tap counts as by hand~Called.swift~        tapped = Date(); tappedFor = WKApplication.shared().applicationState == .active ? nil : thing~        tappedFor = thing
a tap counts for two openings~Called.swift~one.tappedFor = nil; ~
a tap that was told late counts for the next~Called.swift~WKApplication.shared().applicationState == .active ? nil : thing~thing
a tap says another thing~Called.swift~        WatchModel.one.tapped(thing)~        WatchModel.one.tapped(thing.map { PhoneAsk.Press(thing: .unlock, id: $0.id) })
a notice of now holds nobody~Called.swift~at <= now && now < end + 20 ? .notice(PhoneAsk.Press(thing: thing, id: id)) : .unsaid~.hand
an old notice holds as a new one~Called.swift~at <= now && now < end + 20 ? .notice(PhoneAsk.Press(thing: thing, id: id)) : .unsaid~.notice(PhoneAsk.Press(thing: thing, id: id))
one that was ended still holds~Called.swift~if let r = UserDefaults.standard.dictionary(forKey: Self.last), r["id"] as? String == over~if let r = UserDefaults.standard.dictionary(forKey: Self.last), r["id"] == nil
a code's tap lets an unlock through~PhoneAsk.swift~return ask == (press.thing == .unlock ? "cosign_unlock" : "cosign_code") && ~return 
for ever~PhoneAsk.swift~ && call == press.id && now < until~ && call == press.id
a press is for any ask of its kind~PhoneAsk.swift~ && call == press.id~
a wiped one is a yes~Called.swift~else { done(); return }~else { Task { @MainActor in Called.one?.opened(by: thing) }; done(); return }
the phone's end of its call ends the press~Called.swift~            // A press stays:~            if tappedFor?.id == over { tappedFor = nil } // A press stays:
the press loses its number~Called.swift~id: r.identifier) }~id: "") }
more than once~PhoneAsk.swift~self == .all ? .all : .nothing~self
one ask has two notices~Called.swift~ UserDefaults.standard.string(forKey: Self.given) != ask.id,~
over for good~PhoneAsk.swift~until = now + (silences > 1 ? Self.long : Self.short) }~until = now + 9e9 }
a second silence as short~PhoneAsk.swift~until = now + (silences > 1 ? Self.long : Self.short) }~until = now + Self.short }
no silence after three~PhoneAsk.swift~if shown.count >= Self.most {~if false {
a tap alone sets it back~Called.swift~        WatchModel.one.tapped(thing)~        Self.answered(); WatchModel.one.tapped(thing)
the older word stays~Called.swift~        UserDefaults.standard.removeObject(forKey: "noticesOver")~
an answer sets nothing back~Called.swift~static func answered() { one?.pace = PhoneAsk.Pace() }~static func answered() {}
every one taken back is free~PhoneAsk.swift~if back % Self.most != 0, let b = before~if let b = before
a run-out is free too~Called.swift~, Date().timeIntervalSince1970 < end - 2 { pace.tookBack() }~, end > 0 { pace.tookBack() }
another's end sets it back~Called.swift~            Self.clear { $0 == over }~            pace.tookBack(); Self.clear { $0 == over }
one taken back keeps its silence~PhoneAsk.swift~shown = b.shown; until = b.until; silences = b.silences }~shown = b.shown }
no day ends it~PhoneAsk.swift~now - until >= 86400 { silences = 0 }~now < 0 { silences = 0 }
a clock set back~PhoneAsk.swift~            until = min(until, now + (silences > 1 ? Self.long : Self.short))\n~
the button does not open the app~Called.swift~options: [.foreground, .authenticationRequired]~options: [.authenticationRequired]
a locked watch takes the press~Called.swift~[.foreground, .authenticationRequired]~[.foreground]
the notice has no button~Called.swift~; c.categoryIdentifier = ask.thing.rawValue~
the buttons are the other's~Called.swift~one(.unlock, tr("Unlock"))~one(.unlock, tr("Send code"))
not allowed is not said~Called.swift~WatchModel.one.silent = !yes~_ = yes
B
while IFS='~' read -r what a b; do
    all=$((all + 1)); A=$a B=$b python3 - "$M" "$d/Bad.swift" <<'P'
import os, sys
t = open(sys.argv[1]).read(); a, b = (os.environ[x].replace("\\n", "\n") for x in "AB")
if t.count(a) != 1: sys.exit(f"broken: {a!r} is there {t.count(a)} times")
open(sys.argv[2], "w").write(t.replace(a, b))
P
    if ! model "$d/Bad.swift"; then echo "NOT BUILT: $what"; elif "$d/model" > "$d/said" 2>&1; then echo "MISSED: $what"; else k=$((k + 1)); echo "caught: $what: $(grep -m1 WRONG "$d/said" | cut -c1-110)"; fi
done <<'B'
an identity for an offer behind~front.value && may.value.open(at: Self.now) ? identity.value : nil~identity.value
the shares looked at behind~guard front.value || leaving else { connected = engine.connected; return }~
always as if it were leaving~refresh(leaving: was)~refresh(leaving: true)
an answer does not end it at once~may.value = may.value.answered~break
all after a notice~case .notice(let thing): hold(thing)~case .notice: may.value = .all
not known is as by hand~            may.value = .nothing\n            let n~            may.value = .all\n            let n
an old opening decides~if openings == n, may.value == .nothing, !ended~if true
the press says nothing~        if thing != nil, !front.value, system.reachable { here() }\n~
each look says it~guard abs(now - heres) >= 3 else { return }~
a lost word stays lost~                self?.heres = 0\n~
an early offer is left~if !engine.answerEarly() { here() }~here()
its word is said once~if !engine.answerEarly() { here() }; again() }~if !engine.answerEarly() { here() } }
its word goes on from behind~guard front.value, !engine.connected, system.reachable, may.value.open(at: Self.now) else { break }~
someone joins by a tap~        guard may.value == .all else { return nil }\n~
B
echo "notice: $k of $all broken copies caught"; [ "$k" = "$all" ]
