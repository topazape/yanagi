// SettingsView — #39: contents of the settings window's "General" tab
// (see SettingsRootView; the user dictionary tab is #40's
// UserDictionaryView).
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
    @ObservedObject private var settings = YanagiSettings.shared

    /// A lightweight, ephemeral message reporting the result of a reset
    /// button — not worth the complexity of an Alert; a single line of
    /// Text is enough, and there's no need to auto-dismiss it after a
    /// few seconds either (leaving it up until the next action or window
    /// close is harmless).
    @State private var statusMessage: String?

    /// `nil` means not fetched yet (just opened, or the fetch failed).
    /// The "変換" section stays disabled until this is populated —
    /// showing controls against a placeholder Config and letting the
    /// user act on it would risk overwriting the real current value with
    /// SET_CONFIG.
    @State private var mozcConfig: Mozc_Config_Config?

    /// Same upper bound as `CandidateWindow.pageSize` (9, already
    /// referenced in YanagiInputController's header comments) — the mozc
    /// protocol's own limit. Below 1 there'd be no candidates to show.
    private static let suggestionsSizeRange: ClosedRange<Int> = 1...9

    var body: some View {
        Form {
            Section("候補ウィンドウ") {
                Slider(
                    value: $settings.candidateFontSize,
                    in: YanagiSettings.candidateFontSizeRange,
                    step: 1
                ) {
                    Text("候補フォントサイズ")
                } minimumValueLabel: {
                    Text("小")
                } maximumValueLabel: {
                    Text("大")
                }
                Text("\(Int(settings.candidateFontSize)) pt")
                    .foregroundStyle(.secondary)
            }

            Section("変換") {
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
                            Text("学習を無効化する")
                            Text("シークレットモード——変換履歴・入力予測の学習を保存しない")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Picker("変換履歴の学習", selection: historyLearningLevelBinding) {
                        Text("学習する").tag(Mozc_Config_Config.HistoryLearningLevel.defaultHistory)
                        Text("固定（追加学習しない）").tag(Mozc_Config_Config.HistoryLearningLevel.readOnly)
                        Text("学習しない").tag(Mozc_Config_Config.HistoryLearningLevel.noHistory)
                    }
                    Toggle(isOn: useTypingCorrectionBinding) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("入力補正を使う")
                            Text("タイプミスを自動修正する")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Stepper(value: suggestionsSizeBinding, in: Self.suggestionsSizeRange) {
                        Text("候補の最大表示数: \(mozcConfig.suggestionsSize)")
                    }
                } else {
                    Text("mozc の設定を取得しています…")
                        .foregroundStyle(.secondary)
                }
            }

            Section("履歴") {
                Button("最近使った絵文字をリセット") {
                    RecentEmojiStore.shared.clear()
                    statusMessage = "最近使った絵文字をリセットしました。"
                }
                Button("変換履歴と入力予測の学習をリセット") {
                    resetMozcHistory()
                }
                Text("接続先の Mozc が管理する共有の学習データが対象です。")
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
        .task {
            await loadConfig()
        }
    }

    private func loadConfig() async {
        do {
            mozcConfig = try await MozcBridge.getConfig()
        } catch {
            statusMessage = "Mozc の設定を取得できません。Mozc Server の起動状態を `brew services info mozc-server-macos` で確認してください。 (\(error))"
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
                statusMessage = "設定の反映に失敗しました: \(error)"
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

    /// CLEAR_USER_HISTORY / CLEAR_USER_PREDICTION both act on state
    /// shared across every session on the external Mozc server, so neither needs a
    /// session ID (see MozcClient/MozcClient+MachIPC). A SwiftUI button
    /// action doesn't need to be synchronous, so unlike
    /// YanagiInputController this calls straight into `Task` rather than
    /// going through MozcBridge.runSync.
    private func resetMozcHistory() {
        Task {
            do {
                try await MozcBridge.clearUserHistory()
                try await MozcBridge.clearUserPrediction()
                statusMessage = "変換履歴と入力予測の学習をリセットしました。"
            } catch {
                statusMessage = "リセットに失敗しました: \(error)"
            }
        }
    }
}
