// MozcClient — thin Swift wrapper over Mozc's IPC.
//
// M0 finding: on macOS this is Mach IPC, not a Unix domain socket — see
// MozcClient+MachIPC.swift for the transport and poc/README.md for the
// write-up. This file owns the session/conversion protocol on top of it.

import Foundation
import YanagiMozcProto

/// Client for a running Mozc server. Callers own their individual session IDs.
public actor MozcClient {

    public struct ConversionResult: Sendable {
        public let preedit: String
        public let candidates: [String]
    }

    public enum MozcError: Error, CustomStringConvertible, Sendable {
        case serviceUnavailable(String)
        case handshakeFailed(reason: String)
        case protocolError(String)
        case sessionFailure
        case requestTimedOut

        public var description: String {
            switch self {
            case .serviceUnavailable(let path):
                return "could not reach mozc_server: \(path)"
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

    /// Mach bootstrap service name exposed by the Homebrew LaunchAgent.
    public static let defaultServiceName = "org.mozc.inputmethod.Japanese.Converter.session"

    private let serviceName: String
    private let callTimeout: TimeInterval

    public init(
        serviceName: String = MozcClient.defaultServiceName,
        callTimeout: TimeInterval = 3.0
    ) {
        self.serviceName = serviceName
        self.callTimeout = callTimeout
    }

    // MARK: - Session lifecycle

    public func createSession() async throws -> UInt64 {
        var input = Mozc_Commands_Input()
        input.type = .createSession

        let output = try call(input)
        guard output.hasID, output.id != 0 else {
            throw MozcError.handshakeFailed(reason: "CREATE_SESSION returned no session id")
        }
        return output.id
    }

    public func deleteSession(_ id: UInt64, deadline: DispatchTime? = nil) async throws {
        var input = Mozc_Commands_Input()
        input.type = .deleteSession
        input.id = id
        _ = try call(input, deadline: deadline)
    }

    // MARK: - Conversion

    public func sendRomaji(_ romaji: String, session: UInt64) async throws -> ConversionResult {
        var output = Mozc_Commands_Output()

        // One SEND_KEY per character, exactly like a physical keystroke.
        // The server's romaji-to-kana composer builds the hiragana preedit
        // incrementally; we only need the very last Output.
        for scalar in romaji.unicodeScalars {
            guard scalar.isASCII else {
                throw MozcError.protocolError(
                    "non-ASCII romaji input isn't supported in M0: \(scalar)"
                )
            }

            var input = Mozc_Commands_Input()
            input.type = .sendKey
            input.id = session
            var key = Mozc_Commands_KeyEvent()
            key.keyCode = scalar.value
            input.key = key

            output = try call(input)
        }

        // SEND_KEY alone only ever produces a hiragana preedit — it does
        // not populate candidates. Converting (what pressing Space does)
        // is what turns that preedit into segments with a real candidate
        // list, which is what the exit criterion in issue #2 expects.
        var convert = Mozc_Commands_Input()
        convert.type = .sendKey
        convert.id = session
        var spaceKey = Mozc_Commands_KeyEvent()
        spaceKey.specialKey = .space
        convert.key = spaceKey

        output = try call(convert)

        // The rendered candidate_window only carries whatever page of
        // candidates the (nonexistent, here) UI last scrolled to.
        // all_candidate_words is the flat, complete list the server
        // computed for this conversion — that's what CLI output should
        // show.
        let preedit = output.preedit.segment.map(\.value).joined()
        let candidates = output.allCandidateWords.candidates.map(\.value)
        return ConversionResult(preedit: preedit, candidates: candidates)
    }

    // MARK: - Direct key events (M2: IMKit / candidate window)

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
        return try call(input, deadline: deadline)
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
        return try call(input, deadline: deadline)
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
        return try call(input, deadline: deadline)
    }

    // MARK: - Maintenance (#39: settings window "履歴のリセット")

    /// Clears converted-segment history (`SessionHandler::ClearUserHistory`
    /// → `Engine::ClearUserHistory`) — verified against upstream
    /// `session/session_handler.cc`'s `EvalCommand` dispatch to take no
    /// `Input.id`/session at all, unlike `sendKey`/`sendCommand` above.
    public func clearUserHistory() async throws {
        var input = Mozc_Commands_Input()
        input.type = .clearUserHistory
        _ = try call(input)
    }

    /// Clears prediction-learning data (`ClearUserPrediction`). Same
    /// no-session shape as `clearUserHistory()` above; mozc treats the
    /// two as separate stores (`session_handler.cc`), so both are
    /// exposed as separate calls rather than one combined "reset".
    public func clearUserPrediction() async throws {
        var input = Mozc_Commands_Input()
        input.type = .clearUserPrediction
        _ = try call(input)
    }

    /// Reads the full `Config` proto. Callers wanting to change one field
    /// (e.g. `YanagiSettings`'s "設定画面" toggles — #39) must read-modify-
    /// write through here rather than constructing a `Config` from
    /// scratch: `SET_CONFIG` replaces the whole proto
    /// (`session_handler.cc`'s `SetConfig`), so any field not carried
    /// over from a fresh `getConfig()` call would silently reset to its
    /// proto default.
    public func getConfig() throws -> Mozc_Config_Config {
        var input = Mozc_Commands_Input()
        input.type = .getConfig
        let output = try call(input)
        guard output.hasConfig else {
            throw MozcError.protocolError("GET_CONFIG returned no config")
        }
        return output.config
    }

    /// Updates a setting against the current shared configuration.
    /// The actor runs both IPC calls before taking another Yanagi request.
    public func updateConfig(_ mutate: @Sendable (inout Mozc_Config_Config) -> Void) throws {
        var config = try getConfig()
        mutate(&config)
        var input = Mozc_Commands_Input()
        input.type = .setConfig
        input.config = config
        _ = try call(input)
    }

    // MARK: - Transport

    private func call(_ input: Mozc_Commands_Input, deadline: DispatchTime? = nil) throws -> Mozc_Commands_Output {
        let deadline = deadline ?? .now() + callTimeout
        // A timed-out IMKit callback may have been waiting for the actor.
        // Drop its request before it can change the abandoned session.
        try Task.checkCancellation()
        guard DispatchTime.now() < deadline else { throw MozcError.requestTimedOut }

        let requestData: Data
        do {
            requestData = try input.serializedData()
        } catch {
            throw MozcError.protocolError("failed to serialize Input: \(error)")
        }

        let serverPort = try Self.lookUpConverterPort(serviceName: serviceName)
        defer { Self.releaseConverterPort(serverPort) }
        let responseData = try machCall(requestData, serverPort: serverPort, deadline: deadline)

        let output: Mozc_Commands_Output
        do {
            output = try Mozc_Commands_Output(serializedBytes: responseData)
        } catch {
            throw MozcError.protocolError("failed to parse Output: \(error)")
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
