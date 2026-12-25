// What the two relays ask of a message, answered by apple/Shared/Core/RawJSON.swift
// as it is. In: messages, each a u32 (little-endian) and its bytes. Out: for each a
// line: where its id is, whole and cut; where `method` and `type` are; then whether
// it is an `initialize`, an agent's fill (native-host's startsApp) and a code ask.
import Darwin
import Foundation

let input = FileHandle.standardInput.readDataToEndOfFile()
func show(_ r: Range<Int>?) -> String { r.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "-" }
var out = ""
input.withUnsafeBytes { all in
    var at = 0
    while at + 4 <= all.count {
        let n = Int(UInt32(littleEndian: all.loadUnaligned(fromByteOffset: at, as: UInt32.self)))
        let m = UnsafeRawBufferPointer(rebasing: all[(at + 4)..<(at + 4 + n)])
        at += 4 + n
        let type = RawJSON.string("type", in: m)
        let words = [RawJSON.string("method", in: m) == "initialize", type?.hasPrefix("agent-") == true, type == "code-ask-status"]
        out += [show(RawJSON.requestId(m)), show(RawJSON.requestId(m, cut: true)), show(RawJSON.member("method", in: m)), show(RawJSON.member("type", in: m))].joined(separator: " ")
        out += words.map { $0 ? " y" : " n" }.joined() + "\n"
    }
}
FileHandle.standardOutput.write(Data(out.utf8))
