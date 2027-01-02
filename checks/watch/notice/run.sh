#!/bin/sh
# run.sh VULTI [broken]      the watch's notice (watch/notice) without a watch. VULTI: a checkout of vultisig/vulti at v26.9, only read. On the PATH: Swift 6.4, Python 3.
# 1. put.py goes onto that checkout, after project.py in both its forms, once and not twice; the word lists of the watch find its texts. 2. Its own Swift, with stand-ins
# for Apple's parts, does what it should (main.swift, model/main.swift). `broken`: nineteen broken copies, each has to be caught. That the whole app compiles, that a transfer wakes a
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
    for l in "$d"/words/words/*.json; do grep -q "Tap to approve" "$l" && grep -q "is asking to unlock Vulti" "$l" && grep -q "is asking for a code" "$l" || { echo "WRONG: $l lacks a text"; exit 1; }; done; rm -rf "$d/words"
done
build() { # the folder with the two files -> $d/run
    { echo 'import Foundation'; cat "$1/PhoneAsk.swift"; grep -v '^    @objc(' "$1/Called.swift"; } > "$d/Notice.swift"
    swiftc -swift-version 5 -parse-as-library -module-name N -emit-module -emit-module-path "$d/N.swiftmodule" "$d/Notice.swift" "$here/StandIns.swift" > /dev/null 2>&1 || :
    swiftc -swift-version 5 "$d/Notice.swift" "$here/StandIns.swift" "$here/main.swift" -o "$d/run" 2> "$d/errors" || { grep error "$d/errors" | head -12; return 1; }
}
# WatchModel.swift, and what its guard stands on: an offer without an identity ends before the store is asked.
model() { # a WatchModel.swift -> $d/model
    { echo 'import Foundation'; grep -vE '^import (LocalAuthentication|SwiftUI|WatchKit)$' "$1"; } > "$d/WatchModel.swift"
    swiftc -swift-version 5 "$d/WatchModel.swift" "$here/ModelStandIns.swift" "$here/model/main.swift" -o "$d/model" 2> "$d/errors" || { grep error "$d/errors" | head -12; return 1; }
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
    if build "$d/b" && "$d/run" > "$d/said" 2>&1; then echo "MISSED: $what"; else k=$((k + 1)); echo "caught: $what: $(grep -m1 WRONG "$d/said" | cut -c1-110)"; fi
done <<'B'
an old ask is shown~PhoneAsk.swift~now - at <= holds, ~
an ask from the future~PhoneAsk.swift~, at - now <= 5~
any length of number~PhoneAsk.swift~(1...64).contains($0.utf8.count)~true
in front too~Called.swift~WKApplication.shared().applicationState != .active, ~
the notices pile up~Called.swift~            // One at a time.\n            center.removeAllDeliveredNotifications()~
an end takes all away~Called.swift~center.removeDeliveredNotifications(withIdentifiers: [over])~center.removeAllDeliveredNotifications()
the task goes back before the notice is given~Called.swift~guard giving == 0, ~guard 
the task is kept~Called.swift~        all.forEach { $0.setTaskCompletedWithSnapshot(false) }~
the link's later quiet is not heard~Called.swift~Called.one?.finish() } }~_ = 0 } }
without its window there is no link~Called.swift~        _ = WatchModel.one~
no end to the notices~Called.swift~, may() {~ {
the count is forgotten~Called.swift~return p.takes(Date().timeIntervalSince1970) }~var q = PhoneAsk.Pace(); _ = p; return q.takes(Date().timeIntervalSince1970) }
a tap counts as by hand~Called.swift~        Task { @MainActor in Called.one?.tapped = Date() }~
over for five minutes only~PhoneAsk.swift~if quiet || ~if 
a clock set back~PhoneAsk.swift~.map { min($0, now) }~
the person is asked each time~Called.swift~        asked = true~
B
while IFS='~' read -r what a b; do
    all=$((all + 1)); A=$a B=$b python3 - "$M" "$d/Bad.swift" <<'P'
import os, sys
t = open(sys.argv[1]).read(); a, b = os.environ["A"], os.environ["B"]
if t.count(a) != 1: sys.exit(f"broken: {a!r} is there {t.count(a)} times")
open(sys.argv[2], "w").write(t.replace(a, b))
P
    if model "$d/Bad.swift" && "$d/model" > "$d/said" 2>&1; then echo "MISSED: $what"; else k=$((k + 1)); echo "caught: $what: $(grep -m1 WRONG "$d/said" | cut -c1-110)"; fi
done <<'B'
an identity for an offer behind~front.value ? identity.value : nil~identity.value
the shares looked at behind~guard front.value || leaving else { connected = engine.connected; return }~
always as if it were leaving~refresh(leaving: was)~refresh(leaving: true)
B
echo "notice: $k of $all broken copies caught"; [ "$k" = "$all" ]
