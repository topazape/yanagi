// MozcBridge — synchronous facade over MozcClient's actor-isolated async
// API, for use from IMKit's synchronous callbacks.
//
// IMKInputController.handle(_:client:) must return a Bool synchronously
// on the calling thread — there's no async hook into IMKit's event
// dispatch. That's not actually a mismatch with what's underneath: a
// Mach IPC round trip (MozcClient+MachIPC.swift) is inherently
// synchronous blocking I/O with its own timeout; `MozcClient` only reads
// as `async` because it's an actor. This type bridges the two by running
// the actor call on a `Task` and blocking the caller on a semaphore,
// which is safe here because MozcClient never calls back into IMKit or
// anything else that could deadlock against the thread we're blocking.
//
// One MozcBridge (and one MozcClient) is shared process-wide; session
// IDs are owned per YanagiInputController instance instead, matching one
// controller per IMKit client connection.

import Foundation
import YanagiMozcIPC
import YanagiMozcProto

enum MozcBridge {

    private static let client = MozcClient()

    /// Shared budget for all IPC calls in an input callback, including
    /// candidate navigation and time spent waiting for the IPC actor.
    static func inputDeadline() -> DispatchTime {
        .now() + .milliseconds(200)
    }

    static func createSession() async throws -> UInt64 {
        try await client.createSession()
    }

    static func deleteSession(_ id: UInt64) {
        let deadline = inputDeadline()
        Task { try? await client.deleteSession(id, deadline: deadline) }
    }

    static func sendKey(
        _ keyEvent: Mozc_Commands_KeyEvent, session: UInt64, precedingText: String? = nil, deadline: DispatchTime
    ) throws -> Mozc_Commands_Output {
        try runSync(until: deadline) {
            try await client.sendKey(keyEvent, session: session, precedingText: precedingText, deadline: deadline)
        }
    }

    static func submit(session: UInt64, deadline: DispatchTime) throws -> Mozc_Commands_Output {
        try runSync(until: deadline) { try await client.submit(session: session, deadline: deadline) }
    }

    static func sendCommand(_ command: Mozc_Commands_SessionCommand, session: UInt64, deadline: DispatchTime) throws -> Mozc_Commands_Output {
        try runSync(until: deadline) { try await client.sendCommand(command, session: session, deadline: deadline) }
    }

    /// #39: settings window calls — unlike everything above, these run
    /// from a plain SwiftUI button action, not an IMKit synchronous
    /// callback, so there's no need to go through `runSync`'s
    /// semaphore-blocking bridge. Still funneled through `MozcBridge`
    /// (not `MozcClient` directly) so every Mozc IPC call in the app
    /// goes through one place.
    static func clearUserHistory() async throws {
        try await client.clearUserHistory()
    }

    static func clearUserPrediction() async throws {
        try await client.clearUserPrediction()
    }

    static func getConfig() async throws -> Mozc_Config_Config {
        try await client.getConfig()
    }

    static func updateConfig(_ mutate: @Sendable (inout Mozc_Config_Config) -> Void) async throws {
        try await client.updateConfig(mutate)
    }

    private static func runSync<T: Sendable>(until deadline: DispatchTime, _ operation: @escaping @Sendable () async throws -> T) throws -> T {
        guard DispatchTime.now() < deadline else { throw MozcClient.MozcError.requestTimedOut }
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
            throw MozcClient.MozcError.requestTimedOut
        }
        return try box.result!.get()
    }
}

/// Only the task writes. The caller reads only after the semaphore is
/// signaled, and leaves the result alone if the wait times out.
private final class ResultBox<T>: @unchecked Sendable {
    var result: Result<T, Error>?
}
