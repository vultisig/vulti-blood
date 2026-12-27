// What another app exports to this one (Passwords > Export to app, macOS 26 and later): `CredentialExchange.fetch` of the released app
// (apple/Shared/Core/CredentialExchange.swift at 3f6bfc16). Swift, because Apple's import manager has no other face. It decides nothing: which items count,
// the one-time codes and the rows are Blood's. Found by its class's name while the app runs (blood/ui_shell/exchange.blood), so a program without this file links.
//
// The frame, little-endian; a text or bytes have their length before them, as u32:
//   the exporter's name | u32 items, of all accounts in order | each item: its title | its first address, or "" | u32 credentials of the three kinds, in order | each:
//     u8 1: user name, password ("" for none)    u8 2: secret, issuer, user name ("" for none), algorithm, u32 digits, u32 period    u8 3: a note's text
import AuthenticationServices
import Foundation

@objc(VultiExchange) public final class VultiExchange: NSObject {
    /// Waits: never on the main thread. nil: used already, for another app, or a macOS that has none of it. SECRET: whoever asked overwrites it.
    @objc(rowsForToken:) public static func rows(for token: NSData) -> NSMutableData? {
        guard #available(macOS 26.0, *), token.length == 16 else { return nil }
        var raw = UUID().uuid
        token.getBytes(&raw, length: 16)
        let id = UUID(uuid: raw), done = DispatchSemaphore(value: 0), box = Box()
        Task.detached {
            if let all = try? await ASCredentialImportManager().importCredentials(token: id) { box.frame = frame(all) }
            done.signal()
        }
        done.wait()
        return box.frame
    }
}

private final class Box: @unchecked Sendable { var frame: NSMutableData? }

/// First only counts, then writes into exactly that room: a buffer that grew would leave passwords behind.
private struct Writer {
    var at = 0
    let out: UnsafeMutableRawPointer?

    mutating func raw(_ b: UnsafeRawBufferPointer) {
        if let out, let from = b.baseAddress { memcpy(out + at, from, b.count) }
        at += b.count
    }
    mutating func number(_ n: UInt32) { withUnsafeBytes(of: n.littleEndian) { raw($0) } }
    mutating func kind(_ k: UInt8) { withUnsafeBytes(of: k) { raw($0) } }
    mutating func text(_ s: String) {
        var s = s
        s.withUTF8 { number(UInt32($0.count)); raw(UnsafeRawBufferPointer($0)) }
    }
    mutating func bytes(_ d: Data) {
        number(UInt32(d.count))
        d.withUnsafeBytes { raw($0) }
    }
}

@available(macOS 26.0, *)
private func frame(_ all: ASExportedCredentialData) -> NSMutableData? {
    var count = Writer(out: nil)
    write(all, &count)
    guard let d = NSMutableData(length: count.at) else { return nil }
    var w = Writer(out: d.mutableBytes)
    write(all, &w)
    return d
}

@available(macOS 26.0, *)
private func write(_ all: ASExportedCredentialData, _ w: inout Writer) {
    w.text(all.exporterDisplayName)
    let items = all.accounts.flatMap(\.items)
    w.number(UInt32(items.count))
    for item in items {
        w.text(item.title)
        w.text(item.scope?.urls.first?.absoluteString ?? "")
        // Counted by the same switch that writes, so that the number cannot be another one.
        var known = Writer(out: nil), n: UInt32 = 0
        for c in item.credentials where one(c, &known) { n += 1 }
        w.number(n)
        for c in item.credentials { _ = one(c, &w) }
    }
}

@available(macOS 26.0, *)
private func one(_ c: ASImportableCredential, _ w: inout Writer) -> Bool {
    switch c {
    case .basicAuthentication(let b):
        w.kind(1); w.text(b.userName?.value ?? ""); w.text(b.password?.value ?? "")
    case .totp(let t):
        w.kind(2); w.bytes(t.secret); w.text(t.issuer ?? ""); w.text(t.userName ?? ""); w.text(t.algorithm.rawValue)
        w.number(UInt32(clamping: t.digits)); w.number(UInt32(clamping: t.period))
    case .note(let n):
        w.kind(3); w.text(n.content.value)
    default: return false
    }
    return true
}
