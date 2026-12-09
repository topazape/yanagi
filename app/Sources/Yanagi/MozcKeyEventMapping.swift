// MozcKeyEventMapping — translates an AppKit NSEvent into the
// Mozc_Commands_KeyEvent the server expects.
//
// M2 forwards (almost) every key straight to mozc_server rather than
// re-implementing romaji tables / candidate-navigation keymaps locally —
// see MozcBridge.swift and YanagiInputController.swift for why. This file
// is the one place that knows how a Carbon virtual keycode maps to
// Mozc's SpecialKey enum.

import Cocoa
import YanagiMozcProto

enum MozcKeyEventMapping {

    /// Standard virtual keycodes (Carbon's HIToolbox constants) for the
    /// keys mozc_server's session state machine gives meaning to.
    /// Hardcoded rather than importing Carbon for just these.
    private enum VirtualKey {
        static let returnKey: UInt16 = 0x24
        static let tab: UInt16 = 0x30
        static let space: UInt16 = 0x31
        static let backspace: UInt16 = 0x33
        static let escape: UInt16 = 0x35
        static let leftArrow: UInt16 = 0x7B
        static let rightArrow: UInt16 = 0x7C
        static let downArrow: UInt16 = 0x7D
        static let upArrow: UInt16 = 0x7E
    }

    /// Returns nil for shortcuts that should reach the host application.
    static func keyEvent(for event: NSEvent, isConverting: Bool) -> Mozc_Commands_KeyEvent? {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        guard modifiers.intersection([.command, .option]).isEmpty else { return nil }
        var keyEvent = Mozc_Commands_KeyEvent()

        if modifiers.contains(.control) {
            guard isConverting, modifiers == .control else { return nil }
            // The built-in maps agree on Space and Up during conversion.
            // Sending Ctrl-N verbatim can commit a segment under MS-IME or ATOK.
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "n": keyEvent.specialKey = .space
            case "p": keyEvent.specialKey = .up
            default: return nil
            }
            return keyEvent
        }

        if let special = specialKey(for: event.keyCode) {
            if modifiers.contains(.shift), special == .left || special == .right {
                guard isConverting else { return nil }
                keyEvent.modifierKeys = [.shift]
            }
            keyEvent.specialKey = special
            return keyEvent
        }

        guard let characters = event.characters,
            let scalar = characters.unicodeScalars.first,
            characters.unicodeScalars.count == 1,
            scalar.isASCII
        else {
            return nil
        }

        keyEvent.keyCode = scalar.value
        return keyEvent
    }

    private static func specialKey(for virtualKeyCode: UInt16) -> Mozc_Commands_KeyEvent.SpecialKey? {
        switch virtualKeyCode {
        case VirtualKey.returnKey: return .enter
        case VirtualKey.tab: return .tab
        case VirtualKey.space: return .space
        case VirtualKey.backspace: return .backspace
        case VirtualKey.escape: return .escape
        case VirtualKey.leftArrow: return .left
        case VirtualKey.rightArrow: return .right
        case VirtualKey.downArrow: return .down
        case VirtualKey.upArrow: return .up
        default: return nil
        }
    }
}
