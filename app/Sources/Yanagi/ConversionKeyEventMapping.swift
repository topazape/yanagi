import Cocoa
import YanagiConversionProto

enum ConversionKeyEventMapping {
    private static let namedKeys: [UInt16: Dojou_Ime_V1_NamedKey] = [
        0x24: .keyEnter,
        0x30: .keyTab,
        0x31: .keySpace,
        0x33: .keyBackspace,
        0x35: .keyEscape,
        0x7B: .keyLeft,
        0x7C: .keyRight,
        0x7D: .keyDown,
        0x7E: .keyUp,
    ]

    static func keyEvent(for event: NSEvent) -> Dojou_Ime_V1_KeyEvent? {
        let flags = event.modifierFlags
        guard flags.intersection([.command, .option]).isEmpty else { return nil }

        var key = Dojou_Ime_V1_KeyEvent()
        if flags.contains(.shift) { key.modifiers.append(.shift) }
        if flags.contains(.control) {
            guard !flags.contains(.shift),
                let character = event.charactersIgnoringModifiers,
                ["n", "p"].contains(character.lowercased()) else { return nil }
            key.modifiers.append(.control)
            key.character = character
            key.unmodifiedCharacter = character
        } else if let named = namedKeys[event.keyCode] {
            key.namedKey = named
        } else {
            guard let text = event.characters, text.unicodeScalars.count == 1,
                text.unicodeScalars.first?.isASCII == true else { return nil }
            key.character = text
        }
        return key
    }
}
