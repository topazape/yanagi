import Foundation
import Testing
import YanagiConversionProto
import YanagiMozcIPC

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

    @Test(.enabled(if: ProcessInfo.processInfo.environment["YANAGI_TEST_COMMON_DOJOU"] == "1"))
    func inputsReachMozcThroughCommonConversion() async throws {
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
            #expect(!second.display.candidates.items.isEmpty)
        } catch {
            try? await client.close(id)
            throw error
        }
        try await client.close(id)
    }
}
