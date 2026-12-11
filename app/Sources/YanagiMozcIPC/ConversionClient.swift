import Darwin
import Foundation
import GRPCCore
import SwiftProtobuf
import YanagiConversionProto

public actor ConversionClient {
    public enum Failure: Error {
        case deadlineExceeded
        case missingDisplay
        case invalidContext
    }

    public static let defaultSocketPath = "/tmp/dojou-\(geteuid())/mozc.sock"
    private let socketPath: String
    private var connection: DojouConnection?

    public init(socketPath: String = ConversionClient.defaultSocketPath) {
        self.socketPath = socketPath
    }

    public func open() async throws -> UInt64 {
        let context: Dojou_Ime_V1_InputContext = try await call(
            Google_Protobuf_Empty(), method: "Open"
        )
        guard context.id != 0 else { throw Failure.invalidContext }
        return context.id
    }

    public func close(_ id: UInt64, deadline: DispatchTime? = nil) async throws {
        let context = Dojou_Ime_V1_InputContext.with { $0.id = id }
        let _: Google_Protobuf_Empty = try await call(context, method: "Close", deadline: deadline)
    }

    public func apply(_ request: Dojou_Ime_V1_ApplyRequest, deadline: DispatchTime) async throws -> Dojou_Ime_V1_ApplyResponse {
        let response: Dojou_Ime_V1_ApplyResponse = try await call(request, method: "Apply", deadline: deadline)
        guard response.hasDisplay else { throw Failure.missingDisplay }
        return response
    }

    public func liveConversion() async throws -> Bool? {
        let setting: Dojou_Ime_V1_LiveConversionSetting = try await call(
            Google_Protobuf_Empty(), service: "ConversionSettings", method: "Get"
        )
        return setting.hasEnabled ? setting.enabled : nil
    }

    public func setLiveConversion(_ enabled: Bool, initializeOnly: Bool = false) async throws -> Bool {
        let request = Dojou_Ime_V1_LiveConversionSetting.with {
            $0.enabled = enabled
            $0.initializeOnly = initializeOnly
        }
        let setting: Dojou_Ime_V1_LiveConversionSetting = try await call(
            request, service: "ConversionSettings", method: "Set"
        )
        return setting.enabled
    }

    private func call<Request: Message, Response: Message>(
        _ request: Request, service: String = "InputMethod", method: String, deadline: DispatchTime? = nil
    ) async throws -> Response {
        try Task.checkCancellation()
        let active = try connection ?? DojouConnection(socketPath: socketPath)
        connection = active
        let now = DispatchTime.now()
        let deadline = deadline ?? now + .seconds(3)
        guard now < deadline else { throw Failure.deadlineExceeded }
        do {
            return try await active.unary(
                request,
                descriptor: MethodDescriptor(fullyQualifiedService: "dojou.ime.v1." + service, method: method, type: .unary),
                timeout: .nanoseconds(deadline.uptimeNanoseconds - now.uptimeNanoseconds)
            )
        } catch let error as RPCError where service == "InputMethod" && error.code == .failedPrecondition {
            throw Failure.invalidContext
        }
    }
}
