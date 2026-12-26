"""Turns a COPY of apple/ (run inside it) into the timing app, "VultiBaseline".

Follows scripts/shots/patch.py. Everything that could reach a real vault, the
keychain, the app group, the other Vulti apps or their network service is cut
at its root; every anchor is asserted, so a moved source stops the build.
Never run in a worktree itself: build.sh copies first.
"""
import os, sys
assert os.path.basename(os.path.dirname(os.getcwd())).startswith("work-"), "run in build.sh's copy only"

def patch(path, pairs):
    s = open(path).read()
    for a, b in pairs:
        assert a in s, (path, a[:90])
        s = s.replace(a, b, 1)
    open(path, 'w').write(s)

# ---- 1. isolation, at the root -------------------------------------------
# The default folder: the test folder, whoever asks.
patch('Shared/Core/Storage.swift', [
 ('        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]\n'
  '        return base.appendingPathComponent("Vulti", isDirectory: true)\n',
  '        return Baseline.root.appendingPathComponent("support", isDirectory: true)\n')])
# The app group and keychain groups: none. The earlier app's id: nobody's.
patch('Shared/Core/MacShared.swift', [
 ('static let bundleId = "org.vulti.mac"', 'static let bundleId = "com.vulti.baselinetime.none"'),
 ('static let appService = "org.vulti.mac"', 'static let appService = "com.vulti.baselinetime.none"'),
 ('static let keychainService = "org.vulti.shared"', 'static let keychainService = "com.vulti.baselinetime.none"'),
 ('static var appGroup: String? { Bundle.main.object(forInfoDictionaryKey: "VultiAppGroup") as? String }',
  'static var appGroup: String? { nil }'),
 ('        Bundle.main.object(forInfoDictionaryKey: "VultiSharedKeychainGroup") as? String\n', '        nil\n')])
# The folder all accounts share, fixed at /Users/Shared/Vulti: the test folder's.
patch('Shared/Core/SharedFolder.swift', [
 ('static let defaultRoot = URL(fileURLWithPath: "/Users/Shared/Vulti", isDirectory: true)',
  'static let defaultRoot = Baseline.root.appendingPathComponent("shared", isDirectory: true)')])
# The browsers' native-messaging folders (and the extension's): never written.
# Part 2 takes out the only place a BrowserService is made; if one were, it stops.
patch('Mac/BrowserService.swift', [
 ('        ExtensionInstall.install()\n        startSafari()\n', '        fatalError("baseline: no browser service")\n        ExtensionInstall.install()\n        startSafari()\n'),
 ('fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)',
  'Baseline.root.appendingPathComponent("browsers", isDirectory: true)')])
patch('Mac/ExtensionInstall.swift', [
 ('    static func install() {\n', '    static func install() {\n        fatalError("baseline: no browser extension")\n')])
# Never opened at login.
patch('Mac/SshAgentService.swift', [
 ('    static func openAtLogin(_ on: Bool) {\n', '    static func openAtLogin(_ on: Bool) {\n        if true { return }\n')])
# A keychain store cannot even be made: the process stops.
patch('Shared/Core/Identity.swift', [
 ('        self.service = service\n        self.accessGroup = accessGroup\n',
  '        self.service = service\n        self.accessGroup = accessGroup\n        fatalError("baseline: the keychain is never used")\n')])
s = open('Shared/Core/Identity.swift').read()
assert '    init(service: String) { self.service = service }' in s
open('Shared/Core/Identity.swift', 'w').write(s.replace(
 '    init(service: String) { self.service = service }',
 '    init(service: String) { self.service = service; fatalError("baseline: the keychain is never used") }', 1))
# A service type of its own: the owner's running Vulti neither sees this app nor is seen.
patch('Shared/Core/Wire.swift', [('"_vulti._tcp"', '"_vultibench._tcp"')])
# tailcat: no public relay map, ever.
patch('Shared/Core/Tailcat.swift', [
 ('static let derpMapURL = ""', 'static let derpMapURL = ProcessInfo.processInfo.environment["VULTI_BENCH_MAP"] ?? "http://127.0.0.1:9/none"'),
 ('"https://tailcat.dev/derpmap.json"', '"http://127.0.0.1:9/none"')])
# No notifications, no system passkey list, no user prompt.
patch('Shared/Core/PasskeyList.swift', [('nonisolated(unsafe) static var enabled = true', 'nonisolated(unsafe) static var enabled = false')])
patch('Shared/Core/DeviceKeys.swift', [
 ('    func authenticate(reason: String) async throws -> AuthGrant {\n        let ctx = LAContext()\n',
  '    func authenticate(reason: String) async throws -> AuthGrant {\n        if true { return AuthGrant(context: nil) }\n        let ctx = LAContext()\n')])

# ---- 2. the Mac entry point (as scripts/shots/patch.py) -------------------
p = 'Mac/VultiMacApp.swift'
s = open(p).read()
# init(): it looks for running copies of the real app and carries its settings over. Gone.
a = s.index('    init() {\n        guard let id = Bundle.main.bundleIdentifier'); b = s.index('    var body: some Scene {')
s = s[:a] + s[b:]
a = s.index('        activityMonitor = NSEvent.addLocalMonitorForEvents('); e = '        watchForLock(model)\n'
b = s.index(e, a) + len(e)
s = s[:a] + '        activityMonitor = 1\n        model.runBaseline()\n' + s[b:]
for old, new in [('Window("Vulti", id: "main")', 'Window(Baseline.appName, id: "main")'), ('MenuBarExtra("Vulti"', 'MenuBarExtra(Baseline.appName')]:
    assert old in s, old
    s = s.replace(old, new, 1)
a = s.index('    static var info: PlatformInfo {')
s = s[:a] + '''    static var info: PlatformInfo {
        PlatformInfo(isMac: true, deviceName: "Bench Mac",
                     store: VaultStore(dir: Baseline.root.appendingPathComponent("mac"), secrets: FileSecrets("mac")))
    }
}
'''
open(p, 'w').write(s)

# ---- 3. the model: software keys kept in the test folder, no sync ---------
patch('Shared/UI/AppModel.swift', [
 ('''        if Tailcat.isLinked || Iroh.isLinked, TailcatNode.shared == nil { TailcatNode.shared = TailcatNode(secrets: store.secrets) }
        startTailcat()
        let (loaded, quickKey, hasMain) = await Task.detached {
            let loaded = await Self.loadIdentity(store)
            #if os(iOS)
            IdentityLoader.share(store.secrets, to: store.quickSecrets)
            #endif
            let qk = QuickKeyLoader.load(store.quickSecrets, create: true)
            store.main.moveMembershipAside()
            return (loaded, qk, store.hasMain)
        }.value
        var idKind = KeyStorage.secureEnclave
        if case .ready(let id, let kind) = loaded { self.identity = id; idKind = kind } else { self.identity = nil }
        applyIdentityCheck(loaded)
        self.quickKey = quickKey
''', '''        let (loaded, quickKey, hasMain) = await Task.detached {
            let keys = FileSecrets("mac")
            let loaded = IdentityLoad.ready(keys.identity(), .software)
            let qk: QuickKey? = keys.quickKey()
            store.main.moveMembershipAside()
            return (loaded, qk, store.hasMain)
        }.value
        if case .ready(let id, _) = loaded { self.identity = id }
        applyIdentityCheck(loaded)
        self.quickKey = quickKey
'''),
 ('        keyStorage = idKind == .software || quickKey?.storage != .secureEnclave ? .software : .secureEnclave\n', '        keyStorage = .secureEnclave\n'),
 # The shared folder (/Users/Shared) is the real apps': not touched.
 ('        setUpSharing()\n        refreshUnsynced()\n', '        refreshUnsynced()\n'),
 ('        startAutoSync()\n        remindAboutInbox()\n    }\n', '    }\n'),
 ('    func remindAboutInbox() {\n', '    func remindAboutInbox() {\n        if true { return }\n'),
 ('    @Published var hasMain = false {\n', '    @Published var benchNav = ""\n    @Published var hasMain = false {\n'),
 # The unlock code: over loopback only, nothing advertised.
 ('''                let server = try HostServer(bonjourName: deviceName)
                self.server = server
                _ = try await server.start()
                let outcome = try await UnlockHost.run(''',
  '''                let server = try HostServer(bonjourName: nil, loopbackOnly: true, tailcat: nil)
                self.server = server
                Baseline.port = try await server.start()
                let outcome = try await UnlockHost.run('''),
])
patch('Shared/UI/AutoSyncModel.swift', [
 ('    func startAutoSync() {\n', '    func startAutoSync() {\n        if true { return }\n'),
 ('    func unlockedForAutoSync(_ d: UnlockedDevice, _ stored: StoredVault) {\n',
  '    func unlockedForAutoSync(_ d: UnlockedDevice, _ stored: StoredVault) {\n        if true { return }\n')])
patch('Shared/UI/HelpViews.swift', [
 ('                guard !UserDefaults.standard.bool(forKey: key) else { return }\n', '                guard key.isEmpty else { return }\n')])

# ---- 4. what the driver presses, and what the list says it shows ----------
patch('Shared/UI/VaultViews.swift', [
 ('            .navigationTitle("Vulti")\n', '            .navigationTitle(Baseline.appName)\n'),
 ('            model.list.view(query: query, sort: sort, filter: filter, factor: way, only: only, shared: pill == .shared, used: model.recentUsed)\n        }\n    }\n',
  '            model.list.view(query: query, sort: sort, filter: filter, factor: way, only: only, shared: pill == .shared, used: model.recentUsed)\n        }.noted(query, openLetter)\n    }\n'),
 ('            .onChange(of: model.membership) { _, m in if m == nil && pill == .withMe { pill = .all } }\n',
  '''            .onChange(of: model.membership) { _, m in if m == nil && pill == .withMe { pill = .all } }
            .onChange(of: model.benchNav) { _, nav in
                if nav.hasPrefix("letter:") { openLetter = nav == "letter:" ? nil : String(nav.dropFirst(7)) }
                if nav.hasPrefix("query:") { query = String(nav.dropFirst(6)) }
            }
'''),
])
print("patched")
