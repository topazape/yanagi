// Per-session key handling for a Mozc composition that is displayed converted.
import YanagiMozcProto

public struct MozcLiveConversion {
    public private(set) var isPreviewing = false

    public init() {}

    public mutating func handle(
        _ key: Mozc_Commands_KeyEvent, previous: Mozc_Commands_Output?,
        enabled: Bool, send: (Mozc_Commands_KeyEvent) throws -> Mozc_Commands_Output
    ) throws -> Mozc_Commands_Output {
        let wasPreviewing = isPreviewing
        isPreviewing = false
        if wasPreviewing {
            // Mozc is already converting. Reveal that conversion on the first Space.
            if key.specialKey == .space, let previous { return previous }
            if [.escape, .enter, .up, .down].contains(key.specialKey) || key.modifierKeys.contains(.shift) {
                return try send(key)
            }
            var cancel = Mozc_Commands_KeyEvent()
            cancel.specialKey = .escape
            _ = try send(cancel)
        }

        let output = try send(key)
        guard enabled, wasPreviewing || previous?.preedit.hasHighlightedPosition != true,
            key.hasKeyCode || key.specialKey == .backspace,
            output.consumed, !output.hasResult, !output.preedit.hasHighlightedPosition,
            !output.preedit.segment.isEmpty
        else { return output }

        let reading = output.preedit.segment.map(\.value).joined()
        // Keep the converted prefix visible across punctuation and unfinished romaji.
        // A cursor inside the reading needs the original composition for editing.
        guard Int(output.preedit.cursor) == reading.unicodeScalars.count,
            let first = reading.unicodeScalars.first, (0x3041...0x3096).contains(first.value),
            reading.unicodeScalars.allSatisfy({
                (0x3041...0x3096).contains($0.value) || $0.value == 0x30FC
                    || "、。，．！？!?".unicodeScalars.contains($0)
                    || (0xFF21...0xFF3A).contains($0.value) || (0xFF41...0xFF5A).contains($0.value)
            })
        else { return output }

        var convert = Mozc_Commands_KeyEvent()
        convert.specialKey = .space
        let converted = try send(convert)
        isPreviewing = converted.preedit.hasHighlightedPosition
        return converted
    }
}
