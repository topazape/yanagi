import Foundation
import Testing
import YanagiMozcIPC
import YanagiMozcProto

struct DojouIntegrationTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["YANAGI_TEST_DOJOU"] == "1"))
    func independentSessionsAndConversion() async throws {

        let client = MozcClient()
        let first = try await client.createSession()
        let second = try await client.createSession()
        do {
            #expect(first != second)
            try await type("かんじ", in: first, using: client)
            try await type("にほん", in: second, using: client)
            let kanji = try await convert(in: first, using: client)
            let candidate = try #require(kanji.allCandidateWords.candidates.first { $0.value == "漢字" })
            var select = Mozc_Commands_SessionCommand()
            select.type = .selectCandidate
            select.id = candidate.id
            _ = try await client.sendCommand(select, session: first)
            let committed = try await client.submit(session: first)
            #expect(committed.result.value == "漢字")
            let japan = try await convert(in: second, using: client)
            #expect(japan.allCandidateWords.candidates.contains { $0.value == "日本" })
        } catch {
            try? await client.deleteSession(first)
            try? await client.deleteSession(second)
            throw error
        }
        try await client.deleteSession(first)
        try await client.deleteSession(second)
    }

    private func type(_ reading: String, in session: UInt64, using client: MozcClient) async throws {
        var key = Mozc_Commands_KeyEvent()
        key.mode = .hiragana
        key.activated = true
        key.keyString = reading
        let output = try await client.sendKey(key, session: session)
        #expect(output.consumed)
    }

    private func convert(in session: UInt64, using client: MozcClient) async throws -> Mozc_Commands_Output {
        var key = Mozc_Commands_KeyEvent()
        key.specialKey = .space
        let output = try await client.sendKey(key, session: session)
        #expect(output.consumed)
        return output
    }
}
