// WRITTEN ONLY, NEVER COMPILED: the machine it was written on has no Swift. An experiment (reports/net/ios-roots.md).
//
// iOS does not tell which roots it trusts, only whether it trusts a chain. This asks it, for the tailcat in Blood
// (tailcat_judge.h). It adds nothing of its own: no pin, no exception, no root.

import CTailcat
import Foundation
import Security

enum ChainJudge {
    /// Once, before the first `tc_client_new` or `tc_server_new`. On iOS every relay is refused without it. On macOS the library reads
    /// the system's roots itself, and is not to be told of this but to compare the two.
    static func register() {
        _ = tc_set_chain_judge { certificates, lengths, count, host in
            guard let certificates, let lengths, let host, let name = String(validatingUTF8: host), count > 0 else { return 0 }
            return autoreleasepool {
                var chain: [Data] = []
                for i in 0..<count {
                    guard let p = certificates[i] else { return 0 }
                    chain.append(Data(bytes: p, count: lengths[i]))
                }
                return ChainJudge.isTrusted(chain, host: name) ? 1 : 0
            }
        }
    }

    /// Whether the system trusts `chain` (DER, the server's own first) for a TLS server at `host`, now. Blocks, and may ask the
    /// network: never on the main thread.
    static func isTrusted(_ chain: [Data], host: String) -> Bool {
        let certificates = chain.compactMap { SecCertificateCreateWithData(nil, $0 as CFData) }
        // One the system cannot read is not left out in silence.
        guard !certificates.isEmpty, certificates.count == chain.count else { return false }
        let policy = SecPolicyCreateSSL(true, host as CFString)
        var trust: SecTrust?
        guard SecTrustCreateWithCertificates(certificates as CFArray, policy, &trust) == errSecSuccess, let trust else { return false }
        return SecTrustEvaluateWithError(trust, nil)
    }
}
