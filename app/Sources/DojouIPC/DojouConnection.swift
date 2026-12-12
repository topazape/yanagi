import Foundation
import GRPCCore
import GRPCNIOTransportHTTP2Posix
import SwiftProtobuf

final class DojouConnection: Sendable {
    private let client: GRPCClient<HTTP2ClientTransport.Posix>
    private let connections: Task<Void, Error>

    init(socketPath: String) throws {
        var config = HTTP2ClientTransport.Posix.Config.defaults
        // Match the input controller's one-second reconnection cadence.
        config.backoff = .init(initial: .milliseconds(200), max: .seconds(1), multiplier: 1.6, jitter: 0.2)
        let transport = try HTTP2ClientTransport.Posix(
            target: .unixDomainSocket(path: socketPath, authority: "localhost"),
            transportSecurity: .plaintext,
            config: config
        )
        let client = GRPCClient(transport: transport)
        self.client = client
        connections = Task { try await client.runConnections() }
    }

    deinit {
        connections.cancel()
    }

    func unary<Request: Message, Response: Message>(
        _ message: Request, descriptor: MethodDescriptor, timeout: Duration
    ) async throws -> Response {
        var options = CallOptions.defaults
        options.timeout = timeout
        options.waitForReady = false
        options.maxRequestMessageBytes = (16 << 20) + 16
        options.maxResponseMessageBytes = (16 << 20) + 16
        return try await client.unary(
            request: ClientRequest(message: message),
            descriptor: descriptor,
            serializer: ProtobufCodec<Request>(),
            deserializer: ProtobufCodec<Response>(),
            options: options
        ) { try $0.message }
    }
}

private struct ProtobufCodec<MessageType: Message>: MessageSerializer, MessageDeserializer {
    func serialize<Bytes: GRPCContiguousBytes>(_ message: MessageType) throws -> Bytes {
        Bytes(try message.serializedBytes() as [UInt8])
    }

    func deserialize<Bytes: GRPCContiguousBytes>(_ bytes: Bytes) throws -> MessageType {
        try bytes.withUnsafeBytes { try MessageType(serializedBytes: Data($0)) }
    }
}
