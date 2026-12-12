// First-launch reminder to refresh the macOS input source list.

import AppKit
import Foundation
import os

enum FirstRunPrompt {
    private static let logger = Logger(
        subsystem: "com.dojou-dev.inputmethod.yanagi", category: "FirstRunPrompt")

    private static let shownKey = "FirstRunLogoutPromptShown"

    /// Best-effort, main-thread only (call from the same
    /// `DispatchQueue.main.async` block `main.swift` already uses for
    /// the other self-registration calls). Safe to call on every
    /// launch — shows nothing after the first time.
    static func showIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: shownKey) else { return }
        defaults.set(true, forKey: shownKey)

        // Yanagi is LSUIElement (no Dock icon, no app menu bar) and never
        // otherwise activates — without this, the alert can render
        // behind whatever the user is currently working in, or not be
        // brought forward at all.
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Yanagi input source registered"
        alert.informativeText =
            "Log out and back in to select Yanagi in the input menu. Start dojou and its configured engine to enable conversion."
        alert.addButton(withTitle: "Log Out Now")
        alert.addButton(withTitle: "Later")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            logOutNow()
        }
    }

    /// Sends the same AppleEvent the Apple menu's own "Log Out" item sends —
    /// macOS shows its normal confirmation (with the usual grace period
    /// to cancel or let open documents save), it isn't an instant,
    /// unconfirmable logout. Best-effort: if this fails, the user still
    /// has the docs' manual instructions.
    private static func logOutNow() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", "tell application \"System Events\" to log out"]
        do {
            try process.run()
        } catch {
            logger.error("Failed to trigger log out: \(error.localizedDescription, privacy: .public)")
        }
    }
}
