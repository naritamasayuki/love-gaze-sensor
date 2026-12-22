import SwiftUI

/// 診断履歴・視線感度設定・プレミアムプランを提供するシートビュー
struct HistoryAndSettingsView: View {
    @ObservedObject var historyStore: DiagnosisHistoryStore
    @ObservedObject var storeManager: StoreManager
    @Binding var sensitivity: GazeSensitivity
    @Binding var isSoundEnabled: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var showFeedbackSheet = false

    var body: some View {
        NavigationStack {
            List {
                // MARK: - 視線感度チューニング
                Section {
                    Picker("settings.sensitivity.label", selection: $sensitivity) {
                        ForEach(GazeSensitivity.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("settings.sound.toggle", isOn: $isSoundEnabled)
                } header: {
                    Text("settings.sensitivity.header")
                } footer: {
                    Text("settings.sensitivity.footer")
                }

                // MARK: - プレミアムプラン（StoreKit 2）
                Section {
                    if storeManager.isPremium {
                        HStack {
                            Image(systemName: "crown.fill")
                                .foregroundColor(.yellow)
                            Text("store.premium.active")
                                .font(.headline)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "sparkles")
                                    .foregroundColor(.pink)
                                Text("store.premium.title")
                                    .font(.headline)
                            }
                            Text("store.premium.description")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Button {
                                Task { await storeManager.purchase() }
                            } label: {
                                HStack {
                                    Spacer()
                                    if storeManager.isLoading {
                                        ProgressView()
                                    } else if let product = storeManager.premiumProduct {
                                        Text("\(String(localized: "store.premium.buy_button")) (\(product.displayPrice))")
                                            .fontWeight(.bold)
                                    } else {
                                        Text("store.premium.buy_button")
                                            .fontWeight(.bold)
                                    }
                                    Spacer()
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.pink)
                            .disabled(storeManager.isLoading)

                            Button("store.premium.restore_button") {
                                Task { await storeManager.restorePurchases() }
                            }
                            .font(.caption)
                            .disabled(storeManager.isLoading)
                        }
                        .padding(.vertical, 4)
                    }

                    if let statusMessage = storeManager.statusMessage {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("store.section.header")
                }

                // MARK: - 診断履歴
                Section {
                    if historyStore.records.isEmpty {
                        Text("history.empty")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(historyStore.records) { record in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(record.profile.title)
                                        .font(.subheadline.bold())
                                    HStack(spacing: 8) {
                                        Text(record.date.formatted(date: .abbreviated, time: .shortened))
                                        Text("•")
                                        Text(record.mode.localizedLabel)
                                    }
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                }
                                Spacer()
                                Text("\(record.score)%")
                                    .font(.title3.bold())
                                    .foregroundColor(record.profile.badgeColor)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("history.section.header")
                        Spacer()
                        if !historyStore.records.isEmpty {
                            Button("history.clear_button", role: .destructive) {
                                historyStore.clearAll()
                            }
                            .font(.caption)
                        }
                    }
                } footer: {
                    Text(storeManager.isPremium ? "history.limit.premium" : "history.limit.free")
                }

                // MARK: - 匿名フィードバック
                Section {
                    Button {
                        showFeedbackSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "bubble.left.and.exclamationmark.bubble.right.fill")
                                .foregroundColor(.cyan)
                            Text("settings.feedback.open_button")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .foregroundColor(.primary)
                } header: {
                    Text("settings.feedback.section.header")
                } footer: {
                    Text("settings.feedback.section.footer")
                }
            }
            .navigationTitle("settings.nav_title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("common.done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showFeedbackSheet) {
                AnonymousFeedbackView()
            }
        }
    }
}
