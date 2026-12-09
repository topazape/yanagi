// UninstallerDeployment.swift — copies the bundled "Uninstall Yanagi.app"
// helper out to /Applications/ on first launch (#33 follow-up).
//
// Without this, getting Uninstall Yanagi.app somewhere permanent meant a
// second explicit drag in the .dmg (Yanagi.app → Input Methods, Uninstall
// Yanagi.app → Applications) — no ordinary Mac app asks for two drags to
// two different folders, and it's an easy way to end up with Uninstall
// Yanagi.app dragged into Input Methods by mistake instead (it doesn't
// belong there; it's a plain AppleScript app, not an IMKit bundle).
// Yanagi.app now embeds a prebuilt copy of it in its own
// Contents/Resources/ (see scripts/build-app.sh) and deploys it here —
// one drag, same as any other Mac app.
//
// Writing to /Applications/ doesn't need admin privileges the way
// /Library/Input Methods/ does: it's root:admin/0775, and the logged-in
// user is normally in the admin group, so a plain FileManager copy
// succeeds without a password prompt (confirmed — this is also why
// Finder never prompts when *you* drag an app into Applications).
//
// If Yanagi.app never gets to run at all (e.g. scripts/install-yanagi.sh
// fails partway through), this deployment step never runs and there's
// no GUI fallback for it — remove /Library/Input Methods/Yanagi.app by
// hand in Finder instead, or use scripts/uninstall-ime.sh from a clone
// of the repo (see app/README.md's "Prebuilt install" section).

import Foundation
import os

enum UninstallerDeployment {
    private static let logger = Logger(
        subsystem: "com.topazape.inputmethod.yanagi", category: "UninstallerDeployment")

    private static let destinationURL = URL(fileURLWithPath: "/Applications/Uninstall Yanagi.app")

    /// Best-effort — never blocks startup on failure. Safe to call on
    /// every launch: a no-op once the destination already exists.
    static func deployIfNeeded() {
        guard !FileManager.default.fileExists(atPath: destinationURL.path) else { return }

        let sourceURL = Bundle.main.bundleURL.appendingPathComponent(
            "Contents/Resources/Uninstall Yanagi.app")
        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            // Not fatal — the .dmg's own top-level copy (or
            // uninstall-ime.sh, for anyone who built from source) is
            // still there as a fallback.
            logger.error("Bundled Uninstall Yanagi.app not found at \(sourceURL.path, privacy: .public)")
            return
        }

        do {
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            logger.info("Deployed Uninstall Yanagi.app to /Applications")
        } catch {
            logger.error(
                "Failed to deploy Uninstall Yanagi.app to /Applications: \(error.localizedDescription, privacy: .public)"
            )
        }
    }
}
