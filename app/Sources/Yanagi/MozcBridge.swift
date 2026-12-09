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

    static func createSession() throws -> UInt64 {
        try runSync { try await client.createSession() }
    }

    static func deleteSession(_ id: UInt64) throws {
        try runSync { try await client.deleteSession(id) }
    }

    static func sendKey(_ keyEvent: Mozc_Commands_KeyEvent, session: UInt64) throws -> Mozc_Commands_Output {
        try runSync { try await client.sendKey(keyEvent, session: session) }
    }

    static func submit(session: UInt64) throws -> Mozc_Commands_Output {
        try runSync { try await client.submit(session: session) }
    }

    static func sendCommand(_ command: Mozc_Commands_SessionCommand, session: UInt64) throws -> Mozc_Commands_Output {
        try runSync { try await client.sendCommand(command, session: session) }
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

    private static func runSync<T: Sendable>(_ operation: @escaping @Sendable () async throws -> T) throws -> T {
        let semaphore = DispatchSemaphore(value: 0)
        let box = ResultBox<T>()
        Task {
            do {
                box.result = .success(try await operation())
            } catch {
                box.result = .failure(error)
            }
            semaphore.signal()
        }
        semaphore.wait()
        return try box.result!.get()
    }
}

/// Plain mutable box to carry the `Task`'s result back across the
/// semaphore hand-off. `@unchecked Sendable` is safe here specifically
/// because `semaphore.wait()` below only returns after the `Task` body
/// has finished writing `result` and signaled — there's no concurrent
/// access, just a hand-off.
private final class ResultBox<T>: @unchecked Sendable {
    var result: Result<T, Error>?
}
