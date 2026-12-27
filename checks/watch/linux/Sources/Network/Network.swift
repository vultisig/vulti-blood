// What Connection.swift names of Apple's Network, for a TCP stream that a watch never opens.
import Foundation

public enum NWEndpoint: Sendable {}
public struct NWParameters: Sendable { public static let tcp = NWParameters() }
public final class NWConnection: @unchecked Sendable {
    public enum State { case setup, preparing, ready, cancelled, failed(Error), waiting(Error) }
    public enum SendCompletion { case contentProcessed(@Sendable (Error?) -> Void) }
    public final class ContentContext: Sendable { public static let finalMessage = ContentContext(), defaultMessage = ContentContext() }
    public var stateUpdateHandler: (@Sendable (State) -> Void)?
    public init(to: NWEndpoint, using: NWParameters) {}
    public func start(queue: DispatchQueue) { fatalError("no network here") }
    public func send(content: Data?, contentContext: ContentContext = .defaultMessage, isComplete: Bool = true, completion: SendCompletion) { fatalError("no network here") }
    public func receive(minimumIncompleteLength: Int, maximumLength: Int, completion: @escaping @Sendable (Data?, ContentContext?, Bool, Error?) -> Void) { fatalError("no network here") }
    public func cancel() {}
}
