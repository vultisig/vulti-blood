// WRITTEN ONLY, NEVER COMPILED. Apple's judge beside the system's roots read by Blood, on the same relays: judge-mac.sh.
import CTailcat
import Foundation

func text(_ f: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>, UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> Int32) -> String? {
    var out: UnsafeMutablePointer<CChar>?, err: UnsafeMutablePointer<CChar>?
    let s = f(&out, &err)
    defer { tc_free(out); tc_free(err) }
    return s == Int32(TC_OK.rawValue) ? out.map { String(cString: $0) } : nil
}

/// Whether a server and a client of our own find each other at the relay of `region` (JSON) within 9 seconds.
func meets(_ region: String) -> Bool {
    var server: tc_handle = 0, client: tc_handle = 0, token: tc_token = 0, ms: Int32 = 0
    var config = "{\"region\":\(region)}"
    guard config.withCString({ tc_server_new(UnsafeMutablePointer(mutating: $0), &server, nil) }) == 0 else { return false }
    defer { tc_close(server, nil) }
    guard tc_server_start(server, 0, nil) == 0, let info = text({ tc_info(server, 0, $0, $1) }),
          let j = try? JSONSerialization.jsonObject(with: Data(info.utf8)) as? [String: Any], let address = j["address"] as? String else { return false }
    config = "{\"address\":\"\(address)\"}"
    guard config.withCString({ tc_client_new(UnsafeMutablePointer(mutating: $0), &client, nil) }) == 0 else { return false }
    defer { tc_close(client, nil) }
    tc_token_new(9_000_000_000, &token, nil)
    defer { tc_close(token, nil) }
    return tc_client_ping(client, token, &ms, nil) == 0
}

/// The certificates of a PEM file, in its order.
func chain(_ path: String) throws -> [Data] {
    try String(contentsOfFile: path, encoding: .utf8).components(separatedBy: "-----BEGIN CERTIFICATE-----").dropFirst().compactMap {
        Data(base64Encoded: $0.components(separatedBy: "-----END")[0], options: .ignoreUnknownCharacters)
    }
}

let a = CommandLine.arguments
if a.count == 4, a[1] == "chain" {
    // judge-mac chain HOST FILE.pem
    print(ChainJudge.isTrusted(try chain(a[3]), host: a[2]) ? "yes" : "no")
} else if a.count == 3, a[1] == "relay" {
    let region = try String(contentsOfFile: a[2], encoding: .utf8)
    print("roots read by Blood:", meets(region))
    _ = tc_set_chain_judge { _, _, _, _ in 0 }
    print("a judge that says no (has to be false):", meets(region))
    ChainJudge.register()
    print("Apple's judge:", meets(region))
}
