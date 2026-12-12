import Foundation
import Testing
import YanagiConversionProto
import DojouIPC

struct CommonConversionTests {
    @Test
    func protobufSnapshotPreservesUnicodeAndFieldPresence() throws {
        let snapshot = Dojou_Ime_V1_ApplyResponse.with {
            $0.committedText = ["確定"]
            $0.display.preedit.text = "🤝か\u{3099}ﾊ\u{FF9E}"
            $0.display.preedit.caret = 5
        }
        let decoded = try Dojou_Ime_V1_ApplyResponse(serializedBytes: snapshot.serializedData())
        #expect(decoded == snapshot)
        #expect(decoded.display.preedit.text.unicodeScalars.count == 5)
        #expect(decoded.display.preedit.text.utf16.count == 6)
        #expect(!decoded.display.hasCandidates)
    }

    @Test
    func settingsPatchPreservesExplicitFalse() throws {
        let patch = Dojou_Settings_V1_Preferences.with { $0.disableLearning = false }
        let decoded = try Dojou_Settings_V1_Preferences(serializedBytes: patch.serializedData())
        #expect(decoded.hasDisableLearning)
        #expect(!decoded.disableLearning)
        #expect(!decoded.hasHistoryMode)
        #expect(!decoded.hasMaximumCandidates)
        #expect(!decoded.hasTypingCorrection)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["YANAGI_TEST_COMMON_DOJOU"] == "1"))
    func convertAndAcceptCandidate() async throws {
        let client = ConversionClient()
        let id = try await client.open()
        do {
            func apply(_ key: Dojou_Ime_V1_KeyEvent) async throws -> Dojou_Ime_V1_ApplyResponse {
                let request = Dojou_Ime_V1_ApplyRequest.with {
                    $0.contextID = id
                    $0.key = key
                }
                return try await client.apply(request, deadline: .now() + .seconds(3))
            }
            for character in "kanji" {
                let response = try await apply(.with { $0.character = String(character) })
                #expect(response.consumed)
            }
            let space = Dojou_Ime_V1_KeyEvent.with { $0.namedKey = .keySpace }
            let first = try await apply(space)
            #expect(first.consumed)
            #expect(!first.display.preedit.text.isEmpty)
            #expect(first.display.preedit.hasFocusedClause)

            let second = try await apply(space)
            #expect(second.consumed)
            let candidate = try #require(second.display.candidates.items.first { !$0.hasSubCandidates_p })
            let request = Dojou_Ime_V1_ApplyRequest.with {
                $0.contextID = id
                $0.acceptCandidate.revision = second.display.revision
                $0.acceptCandidate.id = candidate.id
            }
            let accepted = try await client.apply(request, deadline: .now() + .seconds(3))
            #expect(accepted.consumed)
            #expect(!accepted.committedText.joined().isEmpty)
        } catch {
            try? await client.close(id)
            throw error
        }
        try await client.close(id)
    }
}
