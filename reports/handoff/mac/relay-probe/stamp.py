"""stamp.py WORK_APP/apple: log lines around the tailcat calls and the first message, in a probe copy only"""
import sys
r = sys.argv[1]
def sub(f, *ps):
    s = open(f"{r}/{f}").read()
    for a, b in ps:
        assert s.count(a) == 1, (f, a, s.count(a)); s = s.replace(a, b)
    open(f"{r}/{f}", "w").write(s)
sub("Shared/Core/HostLocator.swift",
 ("        let started = Date()\n        let searchEnded", '        let started = Date()\n        Log.net("stamp: code read")\n        let searchEnded'),
 ("                        if hold > 0 { _ = try?", '                        Log.net("stamp: hold \\(Int(max(0, hold) * 1000)) ms")\n                        if hold > 0 { _ = try?'),
 ("                        guard !race.isOver, !Task.isCancelled else { throw CancellationError() }\n                        try conn.send(hello)\n                        let reply = try await withTimeout(15) { try await conn.receive() }\n",
  '                        guard !race.isOver, !Task.isCancelled else { throw CancellationError() }\n                        Log.net("stamp: hello out")\n                        try conn.send(hello)\n                        let reply = try await withTimeout(15) { try await conn.receive() }\n                        Log.net("stamp: finish in")\n'))
sub("Shared/Core/Tailcat.swift",
 ("                    try json.withCString { c in try TC.check { tc_client_new(UnsafeMutablePointer(mutating: c), &client, $0) } }\n",
  '                    Log.net("stamp: client_new")\n                    try json.withCString { c in try TC.check { tc_client_new(UnsafeMutablePointer(mutating: c), &client, $0) } }\n                    Log.net("stamp: client_new back")\n'),
 ("                            try TC.check { tc_client_dial(client, token.handle, port, Int32(TC_TCP), &conn, $0) }\n                            break\n",
  '                            try TC.check { tc_client_dial(client, token.handle, port, Int32(TC_TCP), &conn, $0) }\n                            Log.net("stamp: dial back")\n                            break\n'))
sub("Shared/UI/Probe.swift", ('            case "drop":', '            case "drop": Log.net("stamp: picture given")'))
