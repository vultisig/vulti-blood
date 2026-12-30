"""Turns a COPY of the branch's apple/ (run inside it) into the probe app.
Cut, each with its anchor asserted: the keychain, the test-less folders, prompts, notifications, the
browsers, the agent sockets, the public relay, the general clipboard.
Kept as the app has them: every screen, the store, sharing, Bonjour (_vultiblood._tcp), pairing, automatic sync."""
import os, re
assert "/mac3/e13/" in os.getcwd() and os.path.basename(os.path.dirname(os.getcwd())).startswith("work-")
def patch(path, pairs):
    s = open(path).read()
    for a, b in pairs:
        assert a in s, (path, a[:90])
        s = s.replace(a, b, 1)
    open(path, 'w').write(s)
patch('Shared/Core/Storage.swift', [
 ('        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]\n'
  '        return base.appendingPathComponent("Vulti Blood", isDirectory: true)\n',
  '        return Probe.root.appendingPathComponent("support", isDirectory: true)\n')])
patch('Shared/Core/MacShared.swift', [
 ('static var appGroup: String? { Bundle.main.object(forInfoDictionaryKey: "VultiAppGroup") as? String }', 'static var appGroup: String? { nil }'),
 ('        Bundle.main.object(forInfoDictionaryKey: "VultiSharedKeychainGroup") as? String\n', '        nil\n')])
patch('Shared/Core/SharedFolder.swift', [
 ('static let defaultRoot = URL(fileURLWithPath: "/Users/Shared/Vulti Blood", isDirectory: true)',
  'static let defaultRoot = Probe.root.appendingPathComponent("shared", isDirectory: true)')])
patch('Mac/BrowserService.swift', [
 ('        ExtensionInstall.install()\n        startSafari()\n', '        fatalError("probe: no browser service")\n        ExtensionInstall.install()\n        startSafari()\n')])
patch('Mac/ExtensionInstall.swift', [('    static func install() {\n', '    static func install() {\n        fatalError("probe: no browser extension")\n')])
patch('Mac/SshAgentService.swift', [('    static func openAtLogin(_ on: Bool) {\n', '    static func openAtLogin(_ on: Bool) {\n        if true { return }\n')])
patch('Shared/Core/Identity.swift', [
 ('        self.service = service\n        self.accessGroup = accessGroup\n',
  '        self.service = service\n        self.accessGroup = accessGroup\n        fatalError("probe: the keychain is never used")\n'),
 ('    init(service: String) { self.service = service }', '    init(service: String) { self.service = service; fatalError("probe: the keychain is never used") }')])
s = open('Shared/Core/Wire.swift').read(); assert '"_vultiblood._tcp"' in s and '"_vulti._tcp"' not in s
# tailcat: no relay map unless the run names one (VULTI_PROBE_MAP: the relay on this Mac; empty: the app's own default map, one run)
patch('Shared/Core/Tailcat.swift', [
 ('static let derpMapURL = ""', 'static let derpMapURL = Probe.env["VULTI_PROBE_MAP"] ?? "http://127.0.0.1:9/none"'),
 ('        let config = URLSessionConfiguration.ephemeral\n', '        if host == "127.0.0.1" { return 1 }   // the relay on this Mac is not on port 443\n        let config = URLSessionConfiguration.ephemeral\n')])
# VULTI_PROBE_TYPE: another Bonjour type for each USERice and no Tailscale address, so that only tailcat can join them
patch('Shared/Core/Wire.swift', [('static let serviceType = "_vultiblood._tcp"', 'static let serviceType = Probe.env["VULTI_PROBE_TYPE"] ?? "_vbprobe6._tcp"')])
patch('Shared/Core/Tailnet.swift', [('        if let t = testAddresses { return t }\n', '        if Probe.env["VULTI_PROBE_TYPE"] != nil { return [] }\n        if let t = testAddresses { return t }\n')])
patch('Shared/Core/PasskeyList.swift', [('nonisolated(unsafe) static var enabled = true', 'nonisolated(unsafe) static var enabled = false')])
patch('Shared/Core/DeviceKeys.swift', [
 ('    func authenticate(reason: String) async throws -> AuthGrant {\n        let ctx = LAContext()\n',
  '    func authenticate(reason: String) async throws -> AuthGrant {\n        if true { return AuthGrant(context: nil) }\n        let ctx = LAContext()\n')])
s = open('Shared/Core/Clipboard.swift').read(); assert 'NSPasteboard.general' in s
open('Shared/Core/Clipboard.swift', 'w').write(s.replace('NSPasteboard.general', 'NSPasteboard(name: .init("org.vulti.blood.probe"))'))
s = open('Shared/Core/Tailnet.swift').read(); assert 'static let port: UInt16 = 47833\n' in s and '47823' not in s   # the branch's own port, used as it is
open('Shared/Core/Tailnet.swift', 'w').write(s.replace('static let port: UInt16 = 47833\n', 'static let port: UInt16 = 47863\n'))   # attempt 4: the signed app may be running, so the probe has a port and a Bonjour type of its own
# the Mac entry point
p = 'Mac/VultiMacApp.swift'; s = open(p).read()
a = s.index('    init() {\n        guard let id = Bundle.main.bundleIdentifier'); b = s.index('    var body: some Scene {')
s = s[:a] + '    init() { Probe.guardRun() }\n\n' + s[b:]
a = s.index('        activityMonitor = NSEvent.addLocalMonitorForEvents('); e = '        watchForLock(model)\n'; b = s.index(e, a) + len(e)
s = s[:a] + '        activityMonitor = 1\n        model.runProbe()\n' + s[b:]
a = s.index('    static var info: PlatformInfo {')
s = s[:a] + '''    static var info: PlatformInfo {
        PlatformInfo(isMac: true, USERiceName: Probe.USERice,
                     store: VaultStore(dir: VaultStore.appSupport(), secrets: FileSecrets("mac")))
    }
}
'''
open(p, 'w').write(s)
# software keys kept in the test folder, in the place of the keychain's and the Secure Enclave's
patch('Shared/UI/AppModel.swift', [
 ('            let loaded = await Self.loadIdentity(store)\n', '            let loaded = IdentityLoad.ready(FileSecrets("mac").identity(), .software)\n'),
 ('            let qk = QuickKeyLoader.load(store.quickSecrets, create: true)\n', '            let qk: QuickKey? = FileSecrets("mac").quickKey()\n'),
 ('    func remindAboutInbox() {\n', '    func remindAboutInbox() {\n        if true { return }\n'),
 ('    @Published var hasMain = false {\n', '    @Published var probeNav = ""\n    @Published var hasMain = false {\n')])
patch('Shared/UI/HelpViews.swift', [
 ('                guard !UserDefaults.standard.bool(forKey: key) else { return }\n', '                guard Probe.env["VULTI_PROBE_HELP"] != nil, !UserDefaults.standard.bool(forKey: key) else { return }\n')])
# what the list last worked out while drawing itself; and + Login, whose menu a test cannot press
patch('Shared/UI/VaultViews.swift', [
 ('            model.list.view(query: query, sort: sort, filter: filter, factor: way, only: only, shared: pill == .shared, used: model.recentUsed)\n        }\n    }\n',
  '            model.list.view(query: query, sort: sort, filter: filter, factor: way, only: only, shared: pill == .shared, used: model.recentUsed)\n        }.noted(query, openLetter)\n    }\n'),
 ('            .onChange(of: model.membership) { _, m in if m == nil && pill == .withMe { pill = .all } }\n',
  '''            .onChange(of: model.membership) { _, m in if m == nil && pill == .withMe { pill = .all } }
            .onChange(of: model.probeNav) { _, nav in
                if nav == "add" { adding = true }
                if nav == "settings" { settings = true }
                if nav.hasPrefix("query:") { query = String(nav.dropFirst(6)) }
                if nav.hasPrefix("open:") { path = [String(nav.dropFirst(5))] }
                if nav == "back" { path = [] }
                if nav.hasPrefix("item:") { addingItem = itemKinds().first { $0.kind == nav.dropFirst(5) }.map { ItemToAdd(kind: $0) } }
                if nav == "newnote" { path = [NotePage.newRoute] }
                if nav == "newfolder" { naming = .new(in: folder) }
                if nav.hasPrefix("sortby:") { sort = EntrySort(rawValue: String(nav.dropFirst(7))) ?? sort }
                if nav.hasPrefix("filter:") { filter = EntryFilter(rawValue: String(nav.dropFirst(7))) ?? filter }
                if nav.hasPrefix("pill:") { pill = ["all": .all, "shared": .shared, "decoy": .decoy, "withMe": .withMe][String(nav.dropFirst(5))] ?? pill }
                if nav.hasPrefix("mode:") { mode = nav == "mode:files" ? .files : .passwords }
                if nav.hasPrefix("infolder:") { folder = String(nav.dropFirst(9)); path = [] }
                if nav == "codes" { model.codeImport = nil; importingCodes = true }
                if nav == "sort:recent" { sort = .changed }; if nav == "sort:label" { sort = .label }; if nav == "sort:name" { sort = .name }
            }
''')])
# the camera is never asked for: Scan says there is none
patch('Mac/QRScanner.swift', [('        AVCaptureDevice.requestAccess(for: .video) { granted in\n', '        if true { DispatchQueue.main.async { self.showDenied(false) }; return }\n' + '        AVCaptureDevice.requestAccess(for: .video) { granted in\n')])
# attempt 4: the idle check and the lock watch, to be driven by the script
s = open('Shared/UI/AppModel.swift').read(); a = '    private func checkIdle() {'; assert a in s and '    private var lastActivity = Date()' in s
open('Shared/UI/AppModel.swift', 'w').write(s.replace(a, '    func checkIdle() {').replace('    private var lastActivity = Date()', '    var lastActivity = Date()'))
s = open('Mac/VultiMacApp.swift').read(); a = '        activityMonitor = 1\n        model.runProbe()\n'; assert a in s
open('Mac/VultiMacApp.swift', 'w').write(s.replace(a, '        activityMonitor = 1\n        watchForLock(model)\n        model.runProbe()\n'))
# iroh back: a run may turn tailcat off (VULTI_PROBE_TAILCAT=off) and keep iroh to its relay (VULTI_PROBE_IROH=relay: the library's own option)
patch('Shared/Core/Tailcat.swift', [('        self.tailcat = tailcat && Tailcat.isLinked\n', '        self.tailcat = tailcat && Tailcat.isLinked && Probe.env["VULTI_PROBE_TAILCAT"] != "off"\n')])
patch('Shared/Core/Iroh.swift', [('bindMemory(to: UInt8.self).baseAddress, false) })', 'bindMemory(to: UInt8.self).baseAddress, Probe.env["VULTI_PROBE_IROH"] == "relay") })')])
print("patched")
# entry 13: a budget of connections. Every dial that leaves (iroh's, or tailcat's in a rehearsal) is counted and written down; past
# VULTI_PROBE_DIALS none leaves. The rounds of automatic dials wait for the script's "autodial on" when VULTI_PROBE_AUTODIAL=off.
patch('Shared/Core/Tailcat.swift', [
 ('    private func dialIroh(_ address: String, port: UInt16, timeout: Double) async throws -> FramedConnection {\n',
  '    private func dialIroh(_ address: String, port: UInt16, timeout: Double) async throws -> FramedConnection {\n        try Budget.dial("iroh", port)\n'),
 ('    func dialTailcat(_ address: String, port: UInt16, timeout: Double = Tailcat.dialTimeout) async throws -> FramedConnection {\n',
  '    func dialTailcat(_ address: String, port: UInt16, timeout: Double = Tailcat.dialTimeout) async throws -> FramedConnection {\n        try Budget.dial("tailcat", port)\n'),
 ('              let made = IrohEndpoint(key: key) else { return nil }\n', '              Budget.start(), let made = IrohEndpoint(key: key) else { return nil }\n')])
patch('Shared/Core/AutoSync.swift', [('    func round() {\n        guard !node.disabled else { return }\n', '    func round() {\n        guard !node.disabled, Budget.auto else { return }\n')])
print("budget patched")
