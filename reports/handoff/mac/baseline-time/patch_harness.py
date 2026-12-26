"""Adds `--baseline <what> <n>` to a COPY of the harness (run inside its apple/).
Same rules as patch_app.py: a service type of its own, no public relay."""
import os
assert os.path.basename(os.path.dirname(os.getcwd())).startswith("work-"), "run in build.sh's copy only"
def patch(path, pairs):
    s = open(path).read()
    for a, b in pairs:
        assert a in s, (path, a[:90])
        s = s.replace(a, b, 1)
    open(path, 'w').write(s)
patch('Shared/Core/Wire.swift', [('"_vulti._tcp"', '"_vultibench._tcp"')])
patch('Shared/Core/Tailcat.swift', [
 ('static let derpMapURL = ""', 'static let derpMapURL = ProcessInfo.processInfo.environment["VULTI_BENCH_MAP"] ?? "http://127.0.0.1:9/none"'),
 ('"https://tailcat.dev/derpmap.json"', '"http://127.0.0.1:9/none"')])
# The harness keeps its secrets in memory; a keychain store stops the process.
patch('Shared/Core/Identity.swift', [
 ('        self.service = service\n        self.accessGroup = accessGroup\n',
  '        self.service = service\n        self.accessGroup = accessGroup\n        fatalError("baseline: the keychain is never used")\n')])
# The default folder is never asked for.
patch('Shared/Core/Storage.swift', [
 ('        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]\n'
  '        return base.appendingPathComponent("Vulti", isDirectory: true)\n',
  '        fatalError("baseline: the app\'s own folder is never used")\n')])
patch('Harness/main.swift', [
 ('Iroh.override = false\n', '''Iroh.override = false

if let i = CommandLine.arguments.firstIndex(of: "--baseline"), i + 2 < CommandLine.arguments.count {
    try await BaselineBench.run(CommandLine.arguments[i + 1], Int(CommandLine.arguments[i + 2])!)
    loop.stop(); decoy.stop()
    try? FileManager.default.removeItem(at: tmp)
    print("DONE")
    exit(0)
}
''')])
print("patched")
