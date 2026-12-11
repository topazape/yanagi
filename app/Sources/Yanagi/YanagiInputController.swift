import Cocoa
import InputMethodKit
import YanagiConversionProto
import YanagiMozcIPC

@objc(YanagiInputController)
final class YanagiInputController: IMKInputController {

    // IMKit callbacks and the session task's completion run on the main
    // thread. Coordinate retries across controllers for the same service.
    private static var isConnecting = false
    private static var nextConnectionAttempt: TimeInterval = 0

    private var sessionID: UInt64?
    private var connectionTask: Task<Void, Never>?
    private var connectionFailed = false

    private let candidateWindow = CandidateWindowController()

    // Official Mozc avoids these hosts because document access can crash
    // or block while retrieving the selection or its surrounding text.
    private static let unsupportedContextClients: Set<String> = [
        "com.microsoft.Excel",
        "com.microsoft.Powerpoint",
        "com.microsoft.Word",
        "com.evernote.Evernote",
    ]

    private var display = Dojou_Ime_V1_DisplayState()
    private var shortcodeQuery: String?
    private var shortcodeMatches: [String] = []
    private var shortcodeFocusedIndex: Int?

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        connectIfNeeded()
    }

    private func connectIfNeeded() {
        guard sessionID == nil, connectionTask == nil, !Self.isConnecting,
            ProcessInfo.processInfo.systemUptime >= Self.nextConnectionAttempt
        else { return }

        Self.isConnecting = true
        connectionTask = Task { @MainActor [weak self] in
            defer {
                Self.isConnecting = false
                if !Task.isCancelled { self?.connectionTask = nil }
            }
            do {
                let id = try await ConversionBridge.open(legacyLiveConversion: YanagiSettings.shared.legacyLiveConversion)
                guard !Task.isCancelled, let self else {
                    // The focus may have changed while dojou was opening the session.
                    ConversionBridge.close(id)
                    return
                }
                self.sessionID = id
                self.connectionFailed = false
            } catch is CancellationError {
                // A focus change canceled the connection before it was sent.
            } catch {
                Self.deferConnectionAttempts()
                NSLog("Yanagi: failed to open conversion context: \(error)")
                if !Task.isCancelled { self?.connectionFailed = true }
            }
        }
    }

    private static func deferConnectionAttempts() {
        nextConnectionAttempt = ProcessInfo.processInfo.systemUptime + 1
    }

    override func deactivateServer(_ sender: Any!) {
        connectionTask?.cancel()
        connectionTask = nil
        if let client = sender as? IMKTextInput {
            flush(client: client)
        }
        candidateWindow.hide()
        if let sessionID {
            ConversionBridge.close(sessionID)
        }
        sessionID = nil
        display = Dojou_Ime_V1_DisplayState()
        resetCandidateState()
        super.deactivateServer(sender)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, event.type == .keyDown else { return false }
        guard let client = sender as? IMKTextInput else { return false }
        guard let key = ConversionKeyEventMapping.keyEvent(for: event) else { return false }
        guard let sessionID else {
            connectIfNeeded()
            return false
        }
        if shortcodeQuery != nil {
            if key.modifiers.contains(.control) ||
                (key.modifiers.contains(.shift) && [.keyLeft, .keyRight].contains(key.namedKey)) {
                return false
            }
            return handleShortcodeSearchKey(key, client: client)
        }
        if key.character == ":", key.modifiers.allSatisfy({ $0 == .shift }), !display.hasPreedit {
            enterShortcodeSearchMode(client: client)
            return true
        }

        var request = Dojou_Ime_V1_ApplyRequest()
        request.contextID = sessionID
        request.key = key
        if !key.character.isEmpty, !key.modifiers.contains(.control), !display.hasPreedit,
            let surrounding = readSurroundingText(from: client) {
            request.surrounding = surrounding
        }
        do {
            let response = try ConversionBridge.apply(request)
            apply(response, client: client)
            return response.consumed
        } catch {
            let hadComposition = display.hasPreedit
            discardSession(after: error, client: client)
            return hadComposition
        }
    }

    private func readSurroundingText(from client: IMKTextInput) -> Dojou_Ime_V1_SurroundingText? {
        if let bundleID = client.bundleIdentifier(), Self.unsupportedContextClients.contains(bundleID) {
            return nil
        }
        let documentLength = client.length()
        guard (0...1_000).contains(documentLength) else { return nil }
        let selection = client.selectedRange()
        guard (0...documentLength).contains(selection.location),
            (0...(documentLength - selection.location)).contains(selection.length)
        else { return nil }

        func text(at range: NSRange, endingAt offset: Int? = nil) -> String? {
            guard range.length > 0 else { return "" }
            var actual = range
            guard let text = client.string(from: range, actualRange: &actual),
                (1...range.length).contains(actual.length), text.utf16.count == actual.length
            else { return nil }
            if let offset {
                guard actual.location == offset - actual.length else { return nil }
            } else {
                guard actual.location == range.location else { return nil }
            }
            return text
        }

        let start = selection.location
        let end = start + selection.length
        let beforeLength = min(start, 20)
        var surrounding = Dojou_Ime_V1_SurroundingText()
        if let before = text(at: NSRange(location: start - beforeLength, length: beforeLength), endingAt: start) {
            surrounding.before = before
        }
        if let after = text(at: NSRange(location: end, length: min(documentLength - end, 20))) {
            surrounding.after = after
        }
        return surrounding.hasBefore || surrounding.hasAfter ? surrounding : nil
    }

    override func commitComposition(_ sender: Any!) {
        guard let client = sender as? IMKTextInput else { return }
        flush(client: client)
    }

    /// #39: the item shown in the menu bar's Input Source menu. Passing
    /// only `action` with no explicit target has IMKit route it to
    /// whichever object implements the selector — the controller itself
    /// (self) — the same wiring macSKK uses (InputController.swift's
    /// `menu()`). The settings window is a single process-wide
    /// singleton, so it doesn't matter which YanagiInputController
    /// instance this gets called on; it always shows the same window.
    override func menu() -> NSMenu! {
        let menu = NSMenu()
        menu.addItem(
            withTitle: "Settings…",
            action: #selector(showSettings),
            keyEquivalent: ""
        )
        if sessionID == nil, connectionFailed {
            menu.addItem(
                withTitle: "Cannot connect to dojou or Mozc. Check setup…",
                action: #selector(showMozcSetup),
                keyEquivalent: ""
            )
        }
        return menu
    }

    @objc private func showMozcSetup() {
        guard let url = URL(string: "https://github.com/topazape/yanagi#readme") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func showSettings() {
        SettingsWindowController.shared.show()
    }

    private func flush(client: IMKTextInput) {
        guard let sessionID else { return }
        var request = Dojou_Ime_V1_ApplyRequest()
        request.contextID = sessionID
        request.commit = .init()
        do {
            apply(try ConversionBridge.apply(request), client: client)
            resetCandidateState()
        } catch {
            discardSession(after: error, client: client)
        }
    }

    private func resetCandidateState() {
        shortcodeQuery = nil
        shortcodeMatches = []
        shortcodeFocusedIndex = nil
    }

    private func discardSession(after error: Error, client: IMKTextInput) {
        NSLog("Yanagi: lost conversion context: \(error)")
        if let sessionID { ConversionBridge.close(sessionID) }
        sessionID = nil
        connectionFailed = true
        if case .invalidContext? = error as? ConversionClient.Failure {
            connectIfNeeded()
        } else {
            Self.deferConnectionAttempts()
        }
        resetCandidateState()
        apply(Dojou_Ime_V1_ApplyResponse(), client: client)
    }

    /// Enters shortcode search with an empty query — nothing to match
    /// yet, so the candidate window stays hidden until the first
    /// character of the query itself arrives (`appendToShortcodeQuery`).
    /// Still shows the triggering ":" itself as marked text, same as any
    /// other keystroke in this mode — see `updateShortcodeMarkedText`.
    private func enterShortcodeSearchMode(client: IMKTextInput) {
        shortcodeQuery = ""
        shortcodeMatches = []
        shortcodeFocusedIndex = nil
        candidateWindow.hide()
        updateShortcodeMarkedText(client: client)
    }

    /// Routes every keystroke while shortcode search is active (i.e.
    /// `shortcodeQuery != nil`). This search stays in Yanagi.
    private func handleShortcodeSearchKey(_ keyEvent: Dojou_Ime_V1_KeyEvent, client: IMKTextInput) -> Bool {
        switch keyEvent.namedKey {
        case .keyEnter:
            commitShortcodeCandidate(client: client)
            return true
        case .keyTab:
            // On an empty query, Tab browses the full emoji list instead
            // of committing — the discoverable-picker entry point (#19
            // follow-up). A non-empty query already has real matches to
            // commit, so Tab there behaves exactly like Enter, matching
            // Tab's usual "accept the suggestion" role.
            if (shortcodeQuery ?? "").isEmpty {
                browseAllShortcodeCandidates(client: client)
            } else {
                commitShortcodeCandidate(client: client)
            }
            return true
        case .keyEscape:
            commitShortcodeQueryAsLiteralText(client: client)
            return true
        case .keyBackspace:
            deleteLastShortcodeQueryCharacter(client: client)
            return true
        case .keyLeft:
            moveShortcodeFocus(by: -1, client: client)
            return true
        case .keyRight:
            moveShortcodeFocus(by: 1, client: client)
            return true
        case .keyUp:
            moveShortcodeFocus(by: -CandidateListView.gridColumnCount, client: client)
            return true
        case .keyDown:
            moveShortcodeFocus(by: CandidateListView.gridColumnCount, client: client)
            return true
        default:
            break
        }

        if let character = keyEvent.character.first {
            appendToShortcodeQuery(character, client: client)
        }
        return true
    }

    private func appendToShortcodeQuery(_ character: Character, client: IMKTextInput) {
        guard var query = shortcodeQuery else { return }
        query.append(character)
        shortcodeQuery = query
        refreshShortcodeMatches(client: client)
    }

    /// Backspace on an already-empty query (i.e. right after the
    /// triggering ":") exits the mode entirely — mirrors how deleting
    /// past the start of an ordinary composition would end it.
    private func deleteLastShortcodeQueryCharacter(client: IMKTextInput) {
        guard var query = shortcodeQuery else { return }
        guard !query.isEmpty else {
            exitShortcodeSearchMode(client: client)
            return
        }
        query.removeLast()
        shortcodeQuery = query
        refreshShortcodeMatches(client: client)
    }

    private func refreshShortcodeMatches(client: IMKTextInput) {
        guard let query = shortcodeQuery else { return }
        shortcodeMatches = EmojiShortcodeDictionary.shared.search(query)
        shortcodeFocusedIndex = shortcodeMatches.isEmpty ? nil : 0
        updateShortcodeMarkedText(client: client)
        renderShortcodeCandidates(client: client)
    }

    /// Tab-on-empty-query entry point (#19 follow-up) — shows
    /// `RecentEmojiStore`'s most-recently-committed emoji first, then
    /// the rest of `EmojiShortcodeDictionary.allEmoji` (recents removed
    /// from their dictionary-order position, so nothing appears twice)
    /// for browsing instead of a filtered search result. Doesn't touch
    /// `shortcodeQuery` itself (still `""`), so typing right after this
    /// still filters normally via `appendToShortcodeQuery`/
    /// `refreshShortcodeMatches`, and Enter/Escape on the still-empty
    /// query keep committing the fullwidth "：" (see
    /// `commitShortcodeQueryAsLiteralText`) exactly as before — this
    /// only changes what Tab itself does.
    private func browseAllShortcodeCandidates(client: IMKTextInput) {
        let recents = RecentEmojiStore.shared.recentEmoji
        let recentsSet = Set(recents)
        let rest = EmojiShortcodeDictionary.shared.allEmoji.filter { !recentsSet.contains($0) }
        shortcodeMatches = recents + rest
        shortcodeFocusedIndex = shortcodeMatches.isEmpty ? nil : 0
        renderShortcodeCandidates(client: client)
    }

    /// Shows the shortcode buffer itself — ":" plus the query typed so
    /// far — as marked text (underlined, like ordinary preedit). Without
    /// this the user would have no visible feedback for what they've
    /// typed: shortcode search never touches mozc's own preedit, so
    /// nothing about it would otherwise reach the text field at all
    /// until a candidate is actually committed. Deliberately a plain
    /// single-style underline, not `markedText(for:)`'s highlighted-
    /// segment styling — there's no multi-segment concept here to
    /// distinguish.
    private func updateShortcodeMarkedText(client: IMKTextInput) {
        guard let shortcodeQuery else { return }
        let text = ":" + shortcodeQuery
        let attributed = NSAttributedString(string: text, attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue])
        client.setMarkedText(
            attributed,
            selectionRange: NSRange(location: text.utf16.count, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
    }

    private func renderShortcodeCandidates(client: IMKTextInput) {
        guard !shortcodeMatches.isEmpty else {
            candidateWindow.hide()
            return
        }
        candidateWindow.showShortcodeCandidates(shortcodeMatches, focusedIndex: shortcodeFocusedIndex, belowCaret: caretRect(client: client))
    }

    /// `delta` is in flattened `shortcodeMatches` index space — ±1 for
    /// Left/Right, ±`CandidateListView.gridColumnCount` for Up/Down, to
    /// match how that view actually lays the grid out. Out-of-range
    /// moves (top/bottom/either edge of the grid) are no-ops rather than
    /// wrapping — unlike the mozc-backed sub-candidate list above, there
    /// is no "continuous loop back to a parent list" concept here for an
    /// edge to hand off to.
    private func moveShortcodeFocus(by delta: Int, client: IMKTextInput) {
        guard let index = shortcodeFocusedIndex, shortcodeMatches.indices.contains(index + delta) else { return }
        shortcodeFocusedIndex = index + delta
        renderShortcodeCandidates(client: client)
    }

    /// Commits the focused match as plain text via `insertText` — no
    /// `SessionCommand` of any kind, since mozc's session was never
    /// involved in shortcode search to begin with (see `shortcodeQuery`'s
    /// doc comment). No separate call to clear the ":"+query marked text
    /// first: `insertText` replaces whatever marked text is currently
    /// showing, per `IMKTextInput`'s own contract. Records the commit in
    /// `RecentEmojiStore` so `browseAllShortcodeCandidates` surfaces it
    /// next time — not done in `commitShortcodeQueryAsLiteralText`,
    /// since that path never actually selected an emoji.
    private func commitShortcodeCandidate(client: IMKTextInput) {
        guard let index = shortcodeFocusedIndex, shortcodeMatches.indices.contains(index) else {
            // Enter/Tab with no match — same "keep what was typed" call
            // as Escape (see commitShortcodeQueryAsLiteralText) rather
            // than silently discarding it: there's nothing more useful
            // Enter could do here, and dropping the text the user just
            // typed would be surprising.
            commitShortcodeQueryAsLiteralText(client: client)
            return
        }
        let emoji = shortcodeMatches[index]
        RecentEmojiStore.shared.record(emoji)
        shortcodeQuery = nil
        shortcodeMatches = []
        shortcodeFocusedIndex = nil
        candidateWindow.hide()
        client.insertText(emoji, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    /// Escape dismisses the candidate picker but keeps whatever was
    /// typed, committing ":"+query as plain text — the only way to type
    /// a literal ":" at all, since every ":" keystroke enters this mode
    /// (see `isShortcodeSearchTrigger`). Mirrors Slack/GitHub's own
    /// Escape behavior: it closes the suggestion popup, not the text
    /// already typed. No separate call to clear the marked text first:
    /// `insertText` replaces whatever marked text is currently showing,
    /// per `IMKTextInput`'s own contract (same as `commitShortcodeCandidate`).
    ///
    /// A bare ":" (query still empty) becomes the fullwidth "：" —
    /// matches what ordinary Japanese input would have produced for a
    /// lone ":" keystroke (mozc's own conversion candidate), since a
    /// half-width symbol reads as an odd leftover mid-Japanese-input. A
    /// non-empty query almost always mixes in ASCII letters/digits
    /// (that's the whole point of shortcode search), where fullwidth-
    /// converting only the ":" would look inconsistent, so those are
    /// left exactly as typed.
    private func commitShortcodeQueryAsLiteralText(client: IMKTextInput) {
        let query = shortcodeQuery ?? ""
        let text = query.isEmpty ? "：" : ":" + query
        shortcodeQuery = nil
        shortcodeMatches = []
        shortcodeFocusedIndex = nil
        candidateWindow.hide()
        client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    /// Backs out of shortcode search when Backspace deletes past an
    /// already-empty query — unlike Escape above, this drops the ":"
    /// entirely rather than committing it: it's a continuation of
    /// "delete one more character", not a dismissal of typed text.
    /// Clears the ":"+query marked text `updateShortcodeMarkedText` put
    /// up, since nothing is being committed to replace it.
    private func exitShortcodeSearchMode(client: IMKTextInput) {
        shortcodeQuery = nil
        shortcodeMatches = []
        shortcodeFocusedIndex = nil
        candidateWindow.hide()
        client.setMarkedText(
            "",
            selectionRange: NSRange(location: 0, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
    }

    private func apply(_ response: Dojou_Ime_V1_ApplyResponse, client: IMKTextInput) {
        let replacement = NSRange(location: NSNotFound, length: 0)
        for text in response.committedText {
            client.insertText(text, replacementRange: replacement)
        }

        display = response.display
        let preedit = display.preedit
        let text = NSMutableAttributedString(
            string: preedit.text, attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue]
        )
        let offsets = utf16Offsets(in: preedit.text)
        for span in preedit.decorations where span.start < span.end && Int(span.end) < offsets.count {
            let start = offsets[Int(span.start)]
            let range = NSRange(location: start, length: offsets[Int(span.end)] - start)
            switch span.decoration {
            case .highlight, .reverse:
                text.addAttributes([
                    .underlineStyle: NSUnderlineStyle.thick.rawValue,
                    .backgroundColor: NSColor.selectedTextBackgroundColor,
                ], range: range)
            case .doubleUnderline:
                text.addAttribute(.underlineStyle, value: NSUnderlineStyle.double.rawValue, range: range)
            default:
                break
            }
        }
        let caret = offsets[min(Int(preedit.caret), offsets.count - 1)]
        client.setMarkedText(text, selectionRange: NSRange(location: caret, length: 0), replacementRange: replacement)

        if display.candidates.items.isEmpty {
            candidateWindow.hide()
        } else {
            candidateWindow.show(display.candidates, belowCaret: caretRect(client: client))
        }
    }

    /// Caret geometry in screen coordinates, per
    /// `IMKTextInput.attributes(forCharacterIndex:lineHeightRectangle:)`
    /// — the only documented way to place a candidate window under the
    /// caret across arbitrary target apps.
    private func caretRect(client: IMKTextInput) -> NSRect {
        var lineRect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &lineRect)
        return lineRect
    }
}
