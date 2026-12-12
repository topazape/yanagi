import Foundation
import Testing
@testable import Yanagi

struct ClientDocumentContextTests {
    @Test(arguments: ["com.microsoft.Word", "com.evernote.Evernote", "com.microsoft.Excel", "com.microsoft.Powerpoint"])
    func excludedHostDoesNotQueryDocument(_ host: String) {
        let context = ClientDocumentContext.read(
            bundleID: host,
            length: { Issue.record("queried document length"); return 0 },
            selection: { Issue.record("queried selection"); return NSRange() },
            substring: { _, _ in Issue.record("read text"); return nil }
        )
        #expect(context == nil)
    }

    @Test(arguments: [-1, 1_001, NSNotFound])
    func unusableLengthStopsBeforeSelection(_ count: Int) {
        let context = ClientDocumentContext.read(
            bundleID: nil, length: { count },
            selection: { Issue.record("queried selection"); return NSRange() },
            substring: { _, _ in Issue.record("read text"); return nil }
        )
        #expect(context == nil)
    }

    @Test(arguments: [
        NSRange(location: -1, length: 0), NSRange(location: NSNotFound, length: 0),
        NSRange(location: 11, length: 0), NSRange(location: 9, length: 2),
        NSRange(location: 1, length: NSNotFound), NSRange(location: 1, length: -1),
    ])
    func unusableSelectionDoesNotReadText(_ range: NSRange) {
        let context = ClientDocumentContext.read(
            bundleID: nil, length: { 10 }, selection: { range },
            substring: { _, _ in Issue.record("read text"); return nil }
        )
        #expect(context == nil)
    }

    @Test
    func readsTwentyUTF16UnitsOnEachSideOfSelectionAtDocumentLimit() throws {
        let before = String(repeating: "語", count: 18) + "😀"
        let after = "漢\u{3099}" + String(repeating: "🦊", count: 9)
        let document = (String(repeating: "x", count: 950) + before + "選択" + after + "abcdefgh") as NSString
        #expect(document.length == 1_000)
        var requests: [NSRange] = []
        let context = try #require(ClientDocumentContext.read(
            bundleID: "com.apple.TextEdit", length: { document.length },
            selection: { NSRange(location: 970, length: 2) },
            substring: { range, _ in
                requests.append(range)
                return document.substring(with: range)
            }
        ))
        #expect(requests == [NSRange(location: 950, length: 20), NSRange(location: 972, length: 20)])
        #expect(context.before == before)
        #expect(context.after == after)
    }

    @Test(arguments: [0, 7])
    func entireSelectionHasTwoKnownEmptySides(_ count: Int) throws {
        let context = try #require(ClientDocumentContext.read(
            bundleID: nil, length: { count }, selection: { NSRange(location: 0, length: count) },
            substring: { _, _ in Issue.record("read beyond document edge"); return nil }
        ))
        #expect(context.hasBefore && context.before.isEmpty)
        #expect(context.hasAfter && context.after.isEmpty)
    }

    @Test(arguments: [0, 4])
    func unavailableTextAndKnownDocumentEdgeAreDistinct(_ caret: Int) throws {
        let context = try #require(ClientDocumentContext.read(
            bundleID: nil, length: { 4 }, selection: { NSRange(location: caret, length: 0) },
            substring: { _, _ in nil }
        ))
        #expect(context.hasBefore == (caret == 0))
        #expect(context.hasAfter == (caret == 4))
    }

    @Test
    func acceptsShortenedUTF16RangesTouchingSelection() throws {
        let before = String(repeating: "a", count: 19)
        let after = String(repeating: "b", count: 19)
        let document = ("😀" + before + "語" + after + "🦊") as NSString
        let context = try #require(ClientDocumentContext.read(
            bundleID: nil, length: { document.length }, selection: { NSRange(location: 21, length: 1) },
            substring: { range, actual in
                // Both windows cut through a surrogate pair at the end away from the selection.
                switch range {
                case NSRange(location: 1, length: 20): actual.pointee = NSRange(location: 2, length: 19)
                case NSRange(location: 22, length: 20): actual.pointee = NSRange(location: 22, length: 19)
                default:
                    Issue.record("unexpected window: \(range)")
                    return nil
                }
                return document.substring(with: actual.pointee)
            }
        ))
        #expect(context.before == before)
        #expect(context.after == after)
    }

    @Test(arguments: [true, false])
    func rejectsInvalidReplyIndependentlyOnEachSide(_ invalidPrefix: Bool) throws {
        let caret = 3
        for malformed in [
            NSRange(location: invalidPrefix ? 0 : 4, length: 2), // gap at selection
            NSRange(location: invalidPrefix ? 2 : 3, length: 1), // UTF-16 length mismatch
            NSRange(location: NSNotFound, length: 2), NSRange(location: 0, length: NSNotFound),
        ] {
            let context = try #require(ClientDocumentContext.read(
                bundleID: nil, length: { 6 }, selection: { NSRange(location: caret, length: 0) },
                substring: { range, actual in
                    if (range.location == 0) == invalidPrefix {
                        actual.pointee = malformed
                        return "😀"
                    }
                    return "abc"
                }
            ))
            #expect(context.hasBefore == !invalidPrefix)
            #expect(context.hasAfter == invalidPrefix)
        }
    }

    @Test(arguments: ["", "overlong"])
    func omitsContextWhenNeitherReplyFits(_ reply: String) {
        let result = ClientDocumentContext.read(
            bundleID: nil, length: { 2 }, selection: { NSRange(location: 1, length: 0) },
            substring: { _, _ in reply }
        )
        #expect(result == nil)
    }
}
