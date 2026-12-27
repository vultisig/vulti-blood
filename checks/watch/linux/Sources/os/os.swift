// Apple's `os` logging, to nowhere but for errors and faults, which go to standard error.
import Foundation

public enum OSLogPrivacy: Sendable { case `public`, `private` }
public struct OSLogMessage: ExpressibleByStringInterpolation, ExpressibleByStringLiteral {
    let text: String
    public init(stringLiteral s: String) { text = s }
    public init(stringInterpolation s: Interpolation) { text = s.text }
    public struct Interpolation: StringInterpolationProtocol {
        var text = ""
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ s: String) { text += s }
        public mutating func appendInterpolation<T>(_ v: T, privacy: OSLogPrivacy = .private) { text += "\(v)" }
    }
}
public struct Logger: Sendable {
    public init(subsystem: String, category: String) {}
    public func error(_ m: OSLogMessage) { FileHandle.standardError.write(Data("error: \(m.text)\n".utf8)) }
    public func fault(_ m: OSLogMessage) { FileHandle.standardError.write(Data("fault: \(m.text)\n".utf8)) }
}
