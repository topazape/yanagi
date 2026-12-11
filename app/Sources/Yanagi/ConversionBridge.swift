import Foundation
import SwiftProtobuf
import YanagiConversionProto
import YanagiMozcIPC

// IMKit callbacks are synchronous. The transport runs on its own event loop.
enum ConversionBridge {
    private static let client = ConversionClient()

    static func open(legacyLiveConversion: Bool?) async throws -> UInt64 {
        if let legacyLiveConversion {
            _ = try await client.setLiveConversion(legacyLiveConversion, initializeOnly: true)
        }
        return try await client.open()
    }

    static func close(_ id: UInt64) {
        let deadline = DispatchTime.now() + .milliseconds(200)
        Task { try? await client.close(id, deadline: deadline) }
    }

    static func apply(_ request: Dojou_Ime_V1_ApplyRequest) throws -> Dojou_Ime_V1_ApplyResponse {
        let deadline = DispatchTime.now() + .milliseconds(200)
        return try runSync(until: deadline) { try await client.apply(request, deadline: deadline) }
    }

    static func liveConversion(legacy: Bool?) async throws -> Bool {
        if let legacy {
            return try await client.setLiveConversion(legacy, initializeOnly: true)
        }
        return try await client.liveConversion() ?? false
    }

    static func setLiveConversion(_ enabled: Bool) async throws -> Bool {
        try await client.setLiveConversion(enabled)
    }

    private static func runSync<T: Sendable>(until deadline: DispatchTime, _ operation: @escaping @Sendable () async throws -> T) throws -> T {
        guard DispatchTime.now() < deadline else { throw ConversionClient.Failure.deadlineExceeded }
        let semaphore = DispatchSemaphore(value: 0)
        let box = ResultBox<T>()
        let task = Task {
            do {
                box.result = .success(try await operation())
            } catch {
                box.result = .failure(error)
            }
            semaphore.signal()
        }
        guard semaphore.wait(timeout: deadline) == .success else {
            task.cancel()
            throw ConversionClient.Failure.deadlineExceeded
        }
        return try box.result!.get()
    }
}

/// Only the task writes. The caller reads only after the semaphore is
/// signaled, and leaves the result alone if the wait times out.
private final class ResultBox<T>: @unchecked Sendable {
    var result: Result<T, Error>?
}
