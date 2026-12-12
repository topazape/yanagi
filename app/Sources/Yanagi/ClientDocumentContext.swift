import Foundation
import YanagiConversionProto

enum ClientDocumentContext {
    // Querying document state synchronously in these applications can stall or crash the host.
    private static let excludedHosts: Set<String> = [
        "com.evernote.Evernote", "com.microsoft.Excel", "com.microsoft.Powerpoint", "com.microsoft.Word",
    ]
    private static let documentLimit = 1_000
    private static let sideLimit = 20

    static func read(
        bundleID: String?,
        length: () -> Int,
        selection: () -> NSRange,
        substring: (NSRange, NSRangePointer) -> String?
    ) -> Dojou_Ime_V1_SurroundingText? {
        if let bundleID, excludedHosts.contains(bundleID) { return nil }
        let count = length()
        guard (0...documentLimit).contains(count) else { return nil }

        // Validate against the document before adding location and length. Either can be NSNotFound.
        let selected = selection()
        guard (0...count).contains(selected.location),
              (0...(count - selected.location)).contains(selected.length) else { return nil }

        let left = selected.location
        let right = NSMaxRange(selected)
        let prefix = max(0, left - sideLimit)..<left
        let suffix = right..<min(count, right + sideLimit)

        // IMKit may shorten a range at a surrogate pair. Accept only the part
        // still touching the selection, using the actual UTF-16 length.
        func adjacentText(in window: Range<Int>, touching boundary: Int) -> String? {
            if window.isEmpty { return "" }
            let requested = NSRange(window)
            var actual = requested
            guard let text = substring(requested, &actual) else { return nil }
            let units = actual.length
            guard (1...window.count).contains(units), text.utf16.count == units else { return nil }
            let start = boundary == window.upperBound ? boundary - units : boundary
            guard actual == NSRange(location: start, length: units) else { return nil }
            return text
        }

        var result = Dojou_Ime_V1_SurroundingText()
        if let text = adjacentText(in: prefix, touching: left) { result.before = text }
        if let text = adjacentText(in: suffix, touching: right) { result.after = text }
        return result.hasBefore || result.hasAfter ? result : nil
    }
}
