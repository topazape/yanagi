// General settings for Yanagi.
//
// Observes YanagiSettings.shared / RecentEmojiStore.shared directly via
// @ObservedObject, following the existing *.shared pattern (see
// YanagiSettings.swift). Injecting nothing and reading .shared directly is
// fine because this View is only ever used by the single
// SettingsWindowController instance in the process.
//
// Mozc owns the conversion settings. The UI displays a snapshot and
// updates each field against a fresh copy of the server's configuration.

import YanagiMozcProto
import SwiftUI

struct SettingsView: View {
    // Select the property wrapper on SDKs that also expose a State macro.
    private typealias ViewState<Value> = State<Value>

    @ObservedObject private var settings = YanagiSettings.shared

    /// A lightweight, ephemeral message reporting the result of a reset
    /// button — not worth the complexity of an Alert; a single line of
    /// Text is enough, and there's no need to auto-dismiss it after a
    /// few seconds either (leaving it up until the next action or window
    /// close is harmless).
    @ViewState private var statusMessage: String?
    @ViewState private var liveConversion: Bool?
    @ViewState private var savingLiveConversion = false

    /// `nil` means not fetched yet (just opened, or the fetch failed).
    /// The "変換" section stays disabled until this is populated —
    /// showing controls against a placeholder Config and letting the
    /// user act on it would risk overwriting the real current value with
    /// SET_CONFIG.
    @ViewState private var mozcConfig: Mozc_Config_Config?

    /// Same upper bound as `CandidateWindow.pageSize` (9, already
    /// referenced in YanagiInputController's header comments) — the mozc
    /// protocol's own limit. Below 1 there'd be no candidates to show.
    private static let suggestionsSizeRange: ClosedRange<Int> = 1...9

    var body: some View {
        Form {
            Section("Candidate Window") {
                Slider(
                    value: $settings.candidateFontSize,
                    in: YanagiSettings.candidateFontSizeRange,
                    step: 1
                ) {
                    Text("Candidate font size")
                } minimumValueLabel: {
                    Text("Small")
                } maximumValueLabel: {
                    Text("Large")
                }
                Text("\(Int(settings.candidateFontSize)) pt")
                    .foregroundStyle(.secondary)
            }

            Section("Conversion") {
                Toggle("Live Conversion", isOn: Binding(
                    get: { liveConversion ?? false },
                    set: { updateLiveConversion($0) }
                ))
                .disabled(liveConversion == nil || savingLiveConversion)
            }

            Section("Mozc Settings") {
                if let mozcConfig {
                    // Toggle descriptions use a short noun-phrase label
                    // plus a gray caption underneath, matching how System
                    // Settings' own toggles are laid out — not a
                    // parenthetical stuffed mid-label. A parenthetical in
                    // the middle of a label makes it briefly ambiguous
                    // whether it's annotating the noun phrase or the verb
                    // that follows it.
                    Toggle(isOn: incognitoModeBinding) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Disable learning")
                            Text("Incognito mode prevents Mozc from saving conversion and prediction history.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Picker("Conversion history", selection: historyLearningLevelBinding) {
                        Text("Learn from input").tag(Mozc_Config_Config.HistoryLearningLevel.defaultHistory)
                        Text("Use existing history only").tag(Mozc_Config_Config.HistoryLearningLevel.readOnly)
                        Text("Disable history").tag(Mozc_Config_Config.HistoryLearningLevel.noHistory)
                    }
                    Toggle(isOn: useTypingCorrectionBinding) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Enable typing correction")
                            Text("Automatically correct typing errors")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Stepper(value: suggestionsSizeBinding, in: Self.suggestionsSizeRange) {
                        Text("Maximum candidates: \(mozcConfig.suggestionsSize)")
                    }
                } else {
                    Text("Loading Mozc settings…")
                        .foregroundStyle(.secondary)
                }
            }

            Section("History") {
                Button("Clear recent emoji") {
                    RecentEmojiStore.shared.clear()
                    statusMessage = "Recent emoji cleared."
                }
                Button("Clear conversion and prediction history") {
                    resetMozcHistory()
                }
                Text("This clears the shared learning data on the connected Mozc Server.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .task { await loadConfig() }
        .task {
            do {
                liveConversion = try await ConversionBridge.liveConversion(legacy: settings.legacyLiveConversion)
            } catch {
                statusMessage = "Could not load live conversion: \(error)"
            }
        }
    }

    private func updateLiveConversion(_ enabled: Bool) {
        savingLiveConversion = true
        Task {
            defer { savingLiveConversion = false }
            do {
                liveConversion = try await ConversionBridge.setLiveConversion(enabled)
                statusMessage = nil
            } catch {
                statusMessage = "Could not save live conversion: \(error)"
            }
        }
    }

    private func loadConfig() async {
        do {
            mozcConfig = try await MozcBridge.getConfig()
        } catch {
            statusMessage = "Could not load Mozc settings. Check dojou and Mozc with `brew services list`. (\(error))"
        }
    }

    private func updateConfig(_ mutate: @escaping @Sendable (inout Mozc_Config_Config) -> Void) {
        guard var config = mozcConfig else { return }
        mutate(&config)
        mozcConfig = config
        Task {
            do {
                try await MozcBridge.updateConfig(mutate)
                statusMessage = nil
            } catch {
                statusMessage = "Could not apply settings: \(error)"
            }
        }
    }

    private var incognitoModeBinding: Binding<Bool> {
        Binding(
            get: { mozcConfig?.incognitoMode ?? false },
            set: { newValue in updateConfig { $0.incognitoMode = newValue } }
        )
    }

    private var historyLearningLevelBinding: Binding<Mozc_Config_Config.HistoryLearningLevel> {
        Binding(
            get: { mozcConfig?.historyLearningLevel ?? .defaultHistory },
            set: { newValue in updateConfig { $0.historyLearningLevel = newValue } }
        )
    }

    private var useTypingCorrectionBinding: Binding<Bool> {
        Binding(
            get: { mozcConfig?.useTypingCorrection ?? false },
            set: { newValue in updateConfig { $0.useTypingCorrection = newValue } }
        )
    }

    private var suggestionsSizeBinding: Binding<Int> {
        Binding(
            get: { Int(mozcConfig?.suggestionsSize ?? 3) },
            set: { newValue in updateConfig { $0.suggestionsSize = UInt32(newValue) } }
        )
    }

    /// Mozc history is shared across sessions, so the reset requires no input context.
    private func resetMozcHistory() {
        Task {
            do {
                try await MozcBridge.clearUserHistory()
                try await MozcBridge.clearUserPrediction()
                statusMessage = "Conversion and prediction history cleared."
            } catch {
                statusMessage = "Could not clear history: \(error)"
            }
        }
    }
}
