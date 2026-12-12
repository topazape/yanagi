import DojouIPC
import SwiftUI
import YanagiConversionProto

struct SettingsView: View {
    private typealias Preferences = Dojou_Settings_V1_Preferences
    private typealias HistoryMode = Dojou_Settings_V1_HistoryMode
    private typealias ViewState<Value> = State<Value>

    private static let client = SettingsClient()
    @ObservedObject private var settings = YanagiSettings.shared
    @ViewState private var engine: Dojou_Settings_V1_Settings?
    @ViewState private var saving = false
    @ViewState private var statusMessage: String?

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

            if let engine, engine.hasPreferences {
                let prefs = engine.preferences
                Section("Conversion settings") {
                    if prefs.hasDisableLearning {
                        Toggle(isOn: binding(\.disableLearning, prefs)) {
                            Text("Disable learning")
                            Text("Stop saving conversion and prediction history.")
                        }
                    }
                    if prefs.hasHistoryMode {
                        Picker("Conversion history", selection: binding(\.historyMode, prefs)) {
                            Text("Learn from input").tag(HistoryMode.learn)
                            Text("Use existing history only").tag(HistoryMode.readOnly)
                            Text("Disable history").tag(HistoryMode.disabled)
                        }
                    }
                    if prefs.hasTypingCorrection {
                        Toggle(isOn: binding(\.typingCorrection, prefs)) {
                            Text("Enable typing correction")
                            Text("Automatically correct typing errors.")
                        }
                    }
                    if prefs.hasMaximumCandidates {
                        Stepper("Maximum candidates: \(prefs.maximumCandidates)",
                                value: binding(\.maximumCandidates, prefs), in: 1...9)
                    }
                }
                .disabled(saving)
            }

            Section("History") {
                Button("Clear recent emoji") {
                    RecentEmojiStore.shared.clear()
                    statusMessage = "Recent emoji cleared."
                }
                if engine?.canClearHistory == true {
                    Button("Clear conversion and prediction history") {
                        Task {
                            do {
                                try await Self.client.clearHistory()
                                statusMessage = "Conversion and prediction history cleared."
                            } catch {
                                statusMessage = "Could not clear history: \(error)"
                            }
                        }
                    }
                    Text("This clears the selected engine’s shared learning data.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .task {
            do {
                engine = try await Self.client.get()
            } catch {
                statusMessage = "Could not load conversion settings: \(error)"
            }
        }
    }

    private func binding<Value>(_ key: WritableKeyPath<Preferences, Value>, _ prefs: Preferences) -> Binding<Value> {
        Binding(get: { prefs[keyPath: key] }, set: { value in
            guard !saving else { return }
            var change = Preferences()
            change[keyPath: key] = value
            saving = true
            Task { @MainActor in
                defer { saving = false }
                do {
                    engine = try await Self.client.update(change)
                    statusMessage = nil
                } catch {
                    statusMessage = "Could not apply settings: \(error)"
                }
            }
        })
    }
}
