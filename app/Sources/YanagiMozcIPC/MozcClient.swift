import Darwin
import Foundation
import GRPCCore
import YanagiMozcProto

/// Mozc client using dojou's local gRPC service. Callers own their individual session IDs.
public actor MozcClient {

    public enum MozcError: Error, CustomStringConvertible, Sendable {
        case serviceUnavailable(String)
        case handshakeFailed(reason: String)
        case protocolError(String)
        case sessionFailure
        case requestTimedOut

        public var description: String {
            switch self {
            case .serviceUnavailable(let path):
                return "could not reach dojou: \(path)"
            case .handshakeFailed(let reason):
                return "session handshake failed: \(reason)"
            case .protocolError(let message):
                return "protocol error: \(message)"
            case .sessionFailure:
                return "Mozc rejected the request"
            case .requestTimedOut:
                return "Mozc request timed out"
            }
        }
    }

    public static let defaultSocketPath = "/tmp/dojou-\(geteuid())/mozc.sock"

    private let socketPath: String
    private let callTimeout: TimeInterval
    private var connection: DojouConnection?
    private var pending: Task<Void, Never>?

    public init(
        socketPath: String = MozcClient.defaultSocketPath,
        callTimeout: TimeInterval = 3.0
    ) {
        self.socketPath = socketPath
        self.callTimeout = callTimeout
    }

    // MARK: - Session lifecycle

    public func createSession() async throws -> UInt64 {
        var input = Mozc_Commands_Input()
        input.type = .createSession

        let output = try await call(input)
        guard output.hasID, output.id != 0 else {
            throw MozcError.handshakeFailed(reason: "CREATE_SESSION returned no session id")
        }
        return output.id
    }

    public func deleteSession(_ id: UInt64, deadline: DispatchTime? = nil) async throws {
        var input = Mozc_Commands_Input()
        input.type = .deleteSession
        input.id = id
        _ = try await call(input, deadline: deadline)
    }

    // MARK: - Key events and session commands

    /// Sends one raw key event through the session and returns the
    /// server's `Output` unmodified.
    ///
    /// Deliberately no bespoke keymap logic on our side: mozc_server's own
    /// session state machine (PRECOMPOSITION / COMPOSITION / CONVERSION)
    /// already implements what Space / arrow keys / Enter / Escape do —
    /// exactly like every other Mozc client (mac/mozc_imk_input_controller.mm
    /// included). The caller only has to render whatever `Output` says.
    public func sendKey(
        _ keyEvent: Mozc_Commands_KeyEvent, session: UInt64, precedingText: String? = nil, deadline: DispatchTime? = nil
    ) async throws -> Mozc_Commands_Output {
        var input = Mozc_Commands_Input()
        input.type = .sendKey
        input.id = session
        input.key = keyEvent
        if let precedingText {
            input.context.precedingText = precedingText
        }
        return try await call(input, deadline: deadline)
    }

    /// Forces the current composition to commit (`SessionCommand.SUBMIT`),
    /// equivalent to the user pressing Enter. Used when IMKit tears the
    /// composition down from outside (focus loss, IME switch) rather than
    /// from a key event we can just forward.
    public func submit(session: UInt64, deadline: DispatchTime? = nil) async throws -> Mozc_Commands_Output {
        var input = Mozc_Commands_Input()
        input.type = .sendCommand
        input.id = session
        var command = Mozc_Commands_SessionCommand()
        command.type = .submit
        input.command = command
        return try await call(input, deadline: deadline)
    }

    /// Sends a raw `SessionCommand` (e.g. `SUBMIT_CANDIDATE` with an
    /// explicit `Candidate.id`, for cascading sub-candidate windows,
    /// which have no dedicated key — mozc's own UI expects a direct
    /// pick, not keyboard navigation, for those).
    public func sendCommand(_ command: Mozc_Commands_SessionCommand, session: UInt64, deadline: DispatchTime? = nil) async throws -> Mozc_Commands_Output {
        var input = Mozc_Commands_Input()
        input.type = .sendCommand
        input.id = session
        input.command = command
        return try await call(input, deadline: deadline)
    }

    // MARK: - Maintenance (#39: settings window "履歴のリセット")

    /// Clears converted-segment history (`SessionHandler::ClearUserHistory`
    /// → `Engine::ClearUserHistory`) — verified against upstream
    /// `session/session_handler.cc`'s `EvalCommand` dispatch to take no
    /// `Input.id`/session at all, unlike `sendKey`/`sendCommand` above.
    public func clearUserHistory() async throws {
        var input = Mozc_Commands_Input()
        input.type = .clearUserHistory
        _ = try await call(input)
    }

    /// Clears prediction-learning data (`ClearUserPrediction`). Same
    /// no-session shape as `clearUserHistory()` above; mozc treats the
    /// two as separate stores (`session_handler.cc`), so both are
    /// exposed as separate calls rather than one combined "reset".
    public func clearUserPrediction() async throws {
        var input = Mozc_Commands_Input()
        input.type = .clearUserPrediction
        _ = try await call(input)
    }

    /// Reads the full `Config` proto. Callers wanting to change one field
    /// (e.g. `YanagiSettings`'s "設定画面" toggles — #39) must read-modify-
    /// write through here rather than constructing a `Config` from
    /// scratch: `SET_CONFIG` replaces the whole proto
    /// (`session_handler.cc`'s `SetConfig`), so any field not carried
    /// over from a fresh `getConfig()` call would silently reset to its
    /// proto default.
    public func getConfig() async throws -> Mozc_Config_Config {
        try await enqueue { try await self.readConfig() }
    }

    private func readConfig() async throws -> Mozc_Config_Config {
        var input = Mozc_Commands_Input()
        input.type = .getConfig
        let output = try await roundTrip(input, deadline: .now() + callTimeout)
        guard output.hasConfig else {
            throw MozcError.protocolError("GET_CONFIG returned no config")
        }
        return output.config
    }

    /// Updates a setting against the current shared configuration.
    public func updateConfig(_ mutate: @Sendable @escaping (inout Mozc_Config_Config) -> Void) async throws {
        try await enqueue {
            var config = try await self.readConfig()
            mutate(&config)
            var input = Mozc_Commands_Input()
            input.type = .setConfig
            input.config = config
            _ = try await self.roundTrip(input, deadline: .now() + self.callTimeout)
        }
    }

    // Async actor methods can interleave at suspension points. Keep Mozc operations
    // ordered and make each configuration read-modify-write one queued operation.
    private func enqueue<T: Sendable>(_ operation: @escaping () async throws -> T) async throws -> T {
        let previous = pending
        let task = Task {
            await previous?.value
            try Task.checkCancellation()
            return try await operation()
        }
        pending = Task { _ = await task.result }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private func call(_ input: Mozc_Commands_Input, deadline: DispatchTime? = nil) async throws -> Mozc_Commands_Output {
        let deadline = deadline ?? .now() + callTimeout
        return try await enqueue { try await self.roundTrip(input, deadline: deadline) }
    }

    private func roundTrip(_ input: Mozc_Commands_Input, deadline: DispatchTime) async throws -> Mozc_Commands_Output {
        try Task.checkCancellation()
        let now = DispatchTime.now()
        guard now < deadline else { throw MozcError.requestTimedOut }

        let requestData: Data
        do {
            requestData = try input.serializedData()
        } catch {
            throw MozcError.protocolError("could not serialize Mozc Input")
        }

        let responseData: Data
        do {
            let activeConnection = try connection ?? DojouConnection(socketPath: socketPath)
            connection = activeConnection
            let ready = DispatchTime.now()
            guard ready < deadline else { throw MozcError.requestTimedOut }
            let remaining = deadline.uptimeNanoseconds - ready.uptimeNanoseconds
            responseData = try await activeConnection.call(requestData, timeout: .nanoseconds(remaining))
        } catch let error as MozcError {
            throw error
        } catch {
            try Task.checkCancellation()
            switch (error as? RPCError)?.code {
            case .deadlineExceeded:
                throw MozcError.requestTimedOut
            case .unavailable, nil:
                throw MozcError.serviceUnavailable(socketPath)
            default:
                throw MozcError.protocolError("dojou RPC failed")
            }
        }

        let output: Mozc_Commands_Output
        do {
            output = try Mozc_Commands_Output(serializedBytes: responseData)
        } catch {
            throw MozcError.protocolError("could not parse Mozc Output")
        }
        guard output.errorCode == .sessionSuccess else {
            throw MozcError.sessionFailure
        }
        guard output.hasID else {
            throw MozcError.protocolError("Mozc response did not include a session ID field")
        }
        return output
    }
}
