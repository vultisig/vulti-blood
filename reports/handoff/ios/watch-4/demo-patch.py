"""The shot script's demo state (scripts/shots/watch.sh), with more states, each through the app's own lines of text. For the COPY only."""
import sys
a = sys.argv[1]
p = a + '/Watch/WatchModel.swift'; s = open(p).read()
def r(x, y):
    global s
    assert s.count(x) == 1, x
    s = s.replace(x, y, 1)
r("    init() {\n", """    private let demo = ProcessInfo.processInfo.environment["VULTI_SHOT"]
    init() {
        if let demo {
            let phone = demo == "other" ? DeviceNames.fallback : "iPhone"
            if demo != "add" && demo != "passcode" { helps = [Helps(vaultKey: Data([1]), phone: phone)]; connected = demo != "open" && demo != "other" }
            host = phone
            switch demo {
            case "ask": joining = .ask(phone: phone)
            case "unlocked": event(.unlocked(asker: 1))
            case "code": event(.code(asker: 1))
            case "passcode": noPasscode = true
            case "adding": joining = .adding
            case "done": joining = .done(phone: phone)
            case "failed-denied": joined(ProtocolError.denied)
            case "failed-save": joined(StorageError(message: "demo"))
            case "failed-again": joined(ProtocolError.timeout)
            case "far": event(.refused(asker: 1, reason: "far"))
            case "epoch": event(.refused(asker: 1, reason: "epoch"))
            case "locked": event(.refused(asker: 1, reason: "locked"))
            default: break
            }
            return
        }
""")
r("    func phase(_ p: ScenePhase) {\n", "    func phase(_ p: ScenePhase) {\n        if demo != nil { return }\n")
r("        let shown = joining\n", "        if demo != nil { return }\n        let shown = joining\n")
r("        helped = line\n        fade?.cancel()\n", "        helped = line\n        if demo != nil { return }\n        fade?.cancel()\n")
r("        trouble = line\n        troubleFade?.cancel()\n", "        trouble = line\n        if demo != nil { return }\n        troubleFade?.cancel()\n")
open(p, 'w').write(s)
p = a + '/Watch/WatchHome.swift'; s = open(p).read()
r("@State private var stopping = false", '@State private var stopping = ProcessInfo.processInfo.environment["VULTI_SHOT"] == "stop"')
open(p, 'w').write(s)
