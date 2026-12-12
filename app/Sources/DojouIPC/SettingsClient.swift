import GRPCCore
import SwiftProtobuf
import YanagiConversionProto

public actor SettingsClient {
    private let socketPath: String
    private var connection: DojouConnection?

    public init(socketPath: String = ConversionClient.defaultSocketPath) {
        self.socketPath = socketPath
    }

    public func get() async throws -> Dojou_Settings_V1_Settings {
        try await call(Google_Protobuf_Empty(), method: "Get")
    }

    public func update(_ changes: Dojou_Settings_V1_Preferences) async throws -> Dojou_Settings_V1_Settings {
        try await call(changes, method: "Update")
    }

    public func clearHistory() async throws {
        let _: Google_Protobuf_Empty = try await call(Google_Protobuf_Empty(), method: "ClearHistory")
    }

    private func call<Request: Message, Response: Message>(
        _ request: Request, method: String
    ) async throws -> Response {
        let active = try connection ?? DojouConnection(socketPath: socketPath)
        connection = active
        return try await active.unary(
            request,
            descriptor: MethodDescriptor(fullyQualifiedService: "dojou.settings.v1.EngineSettings", method: method, type: .unary),
            timeout: .seconds(6)
        )
    }
}
