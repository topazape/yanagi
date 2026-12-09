// Yanagi — IMKit host process entry point.
//
// Mirrors the bootstrap in google/mozc's mac/main.mm: read the connection
// name IMKit expects from Info.plist, stand up an IMKServer under it, and
// run as a background (LSUIElement) app. No dock icon, no windows — the
// only UI is whatever the target application's text field shows via
// YanagiInputController.

import Cocoa
import InputMethodKit

let bundle = Bundle.main
let connectionName = (bundle.infoDictionary?["InputMethodConnectionName"] as? String) ?? "Yanagi_1_Connection"

// Must be retained for the process lifetime — IMKServer doesn't hold a
// strong reference to itself, and IMKit dispatches to
// YanagiInputController through it.
let server = IMKServer(name: connectionName, bundleIdentifier: bundle.bundleIdentifier)

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

DispatchQueue.main.async {
    InputSourceRegistration.registerIfNeeded()
    // #33: deploy the bundled uninstaller to /Applications/ so it has a
    // permanent home without a second manual drag in the .dmg — see
    // UninstallerDeployment.swift.
    UninstallerDeployment.deployIfNeeded()
    // The reliable (no permission needed) "log out and back in" prompt
    // — see FirstRunPrompt.swift.
    FirstRunPrompt.showIfNeeded()
}

app.run()
