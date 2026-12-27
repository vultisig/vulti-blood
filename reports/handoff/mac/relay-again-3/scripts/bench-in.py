"""In a copy's apple/: the bench of baseline-times.md in the harness (after AutoSyncTest), with one line more, and `--baseline`; the keychain, the app's folder and any relay map refused, as patch_harness.py does. The Bonjour type is NOT touched: that is harness-type.patch's."""
import sys
def patch(path, pairs):
    s = open(path).read()
    for a, b in pairs:
        assert a in s, (path, a[:80]); s = s.replace(a, b, 1)
    open(path, "w").write(s)
b = open(sys.argv[1]).read()
b = "\n".join(l for l in b.split("\n") if not l.startswith("import "))
x = '        result(n, "\\(way): host starts to all logins on the other device", ms(t0))\n'
assert x in b
b = b.replace(x, x + '''        // Not in the baseline: until both devices tell the same fingerprint of the whole log, both have reconciled, and both lists hold all.
        while true {
            let a = await mac.session.fingerprint(), z = await phone.session.fingerprint()
            let ra = await mac.session.reconciled, rz = await phone.session.reconciled
            if a == z && ra && rz && mac.state.contents.entries.count == n && phone.state.contents.entries.count == n { break }
            if ms(t0) > 600_000 { check(false, "both the same: not within 600 s") }
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
        result(n, "\\(way): host starts to both devices the same", ms(t0))
''')
open("Harness/AutoSyncTest.swift", "a").write("\n// ---- the bench\n" + b)
patch("Shared/Core/Tailcat.swift", [('static let derpMapURL = ""', 'static let derpMapURL = "http://127.0.0.1:9/none"'), ('"https://tailcat.dev/derpmap.json"', '"http://127.0.0.1:9/none"')])
patch("Shared/Core/Identity.swift", [("        self.service = service\n        self.accessGroup = accessGroup\n", "        self.service = service\n        self.accessGroup = accessGroup\n        fatalError(\"baseline: the keychain is never used\")\n")])
patch("Shared/Core/Storage.swift", [("        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]\n        return base.appendingPathComponent(\"Vulti\", isDirectory: true)\n", "        fatalError(\"baseline: the app's own folder is never used\")\n")])
patch("Harness/main.swift", [("Iroh.override = false\n", '''Iroh.override = false

if let i = CommandLine.arguments.firstIndex(of: "--baseline"), i + 2 < CommandLine.arguments.count {
    try await BaselineBench.run(CommandLine.arguments[i + 1], Int(CommandLine.arguments[i + 2])!)
    loop.stop(); decoy.stop()
    try? FileManager.default.removeItem(at: tmp)
    print("DONE")
    exit(0)
}
''')])
