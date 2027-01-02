#!/bin/sh
# joint.sh VULTI BLOOD RUST [broken]      the watch's own model, notice, link and engine in one program, as put.py leaves them in the released app, over Blood's core, with a phone
# on the Rust core: what the watch gives before the tap, after it, and by hand (Joint.swift), and how often the share leaves the keychain. Arguments as ../swift.sh's: VULTI a
# checkout of vultisig/vulti at v26.9, BLOOD a folder of mac/blood-ffi/build.sh -o, RUST libvulti_ffi.a. Apple's own parts are stand-ins. Needs Swift, and swift-crypto at the first run.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); vulti=$(cd "$1" && pwd)
d=$(mktemp -d "${TMPDIR:-/tmp}/joint.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
mkdir "$d/co"; for f in apple i18n bindings; do cp -R "$vulti/$f" "$d/co/"; done
python3 "$root/watch/project.py" "$d/co" --rust > /dev/null; python3 "$root/watch/notice/put.py" "$d/co" > /dev/null
ONLY_COPY=1 STEP=build sh "$here/../swift.sh" "$d/co" "$2" "$3" > "$d/log" 2>&1 || { tail -5 "$d/log"; exit 1; }
p=$root/target/watch-joint; mkdir -p "$p"; for f in Sources Package.swift Package.resolved lib; do rm -rf "${p:?}/$f"; mv "$root/target/watch-swift/$f" "$p/"; done; [ -e "$p/swift-crypto" ] || ln -s ../watch-swift/swift-crypto "$p/swift-crypto"
s=$p/Sources/WatchTalk; k=$d/co/apple
python3 - "$here" "$s" "$k" <<'P'
import re, sys
from pathlib import Path
here, s, k = map(Path, sys.argv[1:])
t = (s / "main.swift").read_text(); i = t.index('if CommandLine.arguments.contains("--leaks")')
(s / "main.swift").write_text(t[:i] + (here / "Joint.swift").read_text())
cut = lambda t: re.sub(r"(?m)^import (SwiftUI|WatchKit|WatchConnectivity|UserNotifications|LocalAuthentication)\n", "", t)
app = (k / "Watch/VultiWatchApp.swift").read_text(); a = app.index("// MARK: - The phone asks while this app is closed")
(s / "Notice.swift").write_text("import Foundation\n" + re.sub(r"(?m)^ *@objc\(.*\n", "", app[a:]))
(s / "WatchModel.swift").write_text(cut((k / "Watch/WatchModel.swift").read_text())); (s / "SystemLink.swift").write_text(cut((k / "PhoneWatch/SystemLink.swift").read_text()))
for f in ("System.swift", "Screen.swift"): (s / f).write_text((here / f).read_text())
# The joint run's keychain keeps its items, and counts who reads which.
f = s.parent / "Security/Security.swift"; t = f.read_text()
for name in ("SecItemCopyMatching", "SecItemAdd", "SecItemUpdate"): t, n = re.subn(rf"(?m)^public func {name}\(.*\n", "", t); assert n == 1
t, n = re.subn(r"(?m)^@discardableResult public func SecItemDelete\(.*\n", "", t); assert n == 1
f.write_text(t + '''
public enum Keychain {
    nonisolated(unsafe) static var items: [String: Data] = [:], count: [String: Int] = [:]
    static let lock = NSLock()
    public static func reads(_ account: String) -> Int { lock.withLock { count[account] ?? 0 } }
    static func name(_ q: CFDictionary) -> String { q[kSecAttrAccount] as? String ?? "" }
}
public func SecItemCopyMatching(_ q: CFDictionary, _ out: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    Keychain.lock.withLock { let n = Keychain.name(q); guard let d = Keychain.items[n] else { return errSecItemNotFound }; Keychain.count[n, default: 0] += 1; out?.pointee = d; return errSecSuccess }
}
public func SecItemAdd(_ q: CFDictionary, _: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus { Keychain.lock.withLock { Keychain.items[Keychain.name(q)] = q[kSecValueData] as? Data; return errSecSuccess } }
public func SecItemUpdate(_ q: CFDictionary, _ v: CFDictionary) -> OSStatus { Keychain.lock.withLock { let n = Keychain.name(q); guard Keychain.items[n] != nil else { return errSecItemNotFound }; Keychain.items[n] = v[kSecValueData] as? Data; return errSecSuccess } }
@discardableResult public func SecItemDelete(_ q: CFDictionary) -> OSStatus { Keychain.lock.withLock { Keychain.items.removeValue(forKey: Keychain.name(q)) == nil ? errSecItemNotFound : errSecSuccess } }
''')
P
build() { (cd "$p" && HOME="$d" swift build -c release --product WatchTalk -Xlinker -L"$p/lib" -Xlinker -lvulti_blood -Xlinker -lvulti_ffi -Xlinker -lm) > "$d/log" 2>&1 || { grep error: "$d/log" | sort -u | head -12; return 1; }; }
build; HOME="$d" "$p/.build/release/WatchTalk" ${V:-}
[ "${4:-}" = broken ] || exit 0
n=0 all=0
while IFS='~' read -r what f a b; do
    all=$((all + 1)); cp "$s/$f" "$d/keep"
    A=$a B=$b python3 - "$s/$f" <<'P'
import os, sys
t = open(sys.argv[1]).read(); a, b = os.environ["A"], os.environ["B"]
if t.count(a) != 1: sys.exit(f"broken: {a!r} is there {t.count(a)} times")
open(sys.argv[1], "w").write(t.replace(a, b))
P
    if ! build; then echo "NOT BUILT: $what"; elif HOME="$d" timeout 120 "$p/.build/release/WatchTalk" > "$d/said" 2>&1; then echo "MISSED: $what"; else n=$((n + 1)); echo "caught: $what: $(grep -m1 WRONG "$d/said" | cut -c1-120)"; fi
    cp "$d/keep" "$s/$f"
done <<'B'
an identity while it is behind~WatchModel.swift~front.value && may.value.open(at: Self.now) ? identity.value : nil~identity.value
the store read before the question~Cosigner.swift~if m.t != "bye", !conditions.allows(m.t, m["of"] as? String) {~if m.t != "bye", { _ = vaults(of: peer, in: store); return !conditions.allows(m.t, m["of"] as? String) }() {
no question in the engine~Cosigner.swift~if m.t != "bye", !conditions.allows(m.t, m["of"] as? String) {~if false {
a message waits for the receipt of the one before~CosignLink.swift~if link.inOrder { link.post(next.message, done: next.done); continue }~
a frame waits for it~CosignLink.swift~let early = link.inOrder && !final~let early = false
a tap opens all~WatchModel.swift~case .notice(let thing): hold(thing)~case .notice: may.value = .all
an answer ends nothing~WatchModel.swift~may.value = may.value.answered~break
no codes after a yes~Cosigner.swift~after.takes(m["vault_key"], at: .now)~false
codes before the yes~Cosigner.swift~        var yes: AfterYes?~        var yes: AfterYes? = vaults(of: peer, in: store).first.map { AfterYes(vault: $0.state.vaultKey) }
codes after a code's press~Cosigner.swift~case "cosign_piece": event(~case "cosign_piece": yes = AfterYes(vault: s.vaultKey); event(
a second message with codes~Cosigner.swift~let after = yes; yes = nil~let after = yes
another vault's codes~Cosigner.swift~Data(base64Encoded: key) == vault else~!key.isEmpty else
codes over another session~Cosigner.swift~        var yes: AfterYes?~        struct Last { nonisolated(unsafe) static var yes: AfterYes? }; var yes: AfterYes? { get { Last.yes } set { Last.yes = newValue } }
codes for longer~Cosigner.swift~now - since < .seconds(30)~now - since < .seconds(60)
a code or an unlock in that time~WatchModel.swift~may.value.allows($0, $1, at: Self.now) }~may.value.allows($0, $1, at: Self.now) || may.value == .nothing }
B
echo "notice, joint: $n of $all broken copies caught"; [ "$n" = "$all" ]
