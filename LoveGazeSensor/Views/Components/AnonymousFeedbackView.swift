import SwiftUI

/// アカウントやメールアドレス不要で要望・不具合を送れる匿名フィードバック画面
struct AnonymousFeedbackView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var category: AnonymousFeedbackService.Category = .featureRequest
    @State private var message: String = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var showSuccessAlert = false

    private let service = AnonymousFeedbackService()

    private var trimmedCount: Int {
        message.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    private var canSubmit: Bool {
        !isSubmitting && trimmedCount > 0 && trimmedCount <= AnonymousFeedbackService.maxMessageLength
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label {
                        Text("feedback.privacy.notice")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } icon: {
                        Image(systemName: "lock.shield.fill")
                            .foregroundColor(.cyan)
                    }
                }

                Section {
                    Picker("feedback.category.label", selection: $category) {
                        ForEach(AnonymousFeedbackService.Category.allCases) { item in
                            Text(item.localizedLabel).tag(item)
                        }
                    }
                } header: {
                    Text("feedback.category.header")
                }

                Section {
                    ZStack(alignment: .topLeading) {
                        if message.isEmpty {
                            Text("feedback.message.placeholder")
                                .foregroundColor(.secondary.opacity(0.7))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $message)
                            .frame(minHeight: 140)
                    }
                } header: {
                    Text("feedback.message.header")
                } footer: {
                    HStack {
                        if let errorMessage {
                            Text(errorMessage)
                                .foregroundColor(.red)
                        }
                        Spacer()
                        Text("\(trimmedCount) / \(AnonymousFeedbackService.maxMessageLength)")
                            .foregroundColor(trimmedCount > AnonymousFeedbackService.maxMessageLength ? .red : .secondary)
                    }
                }

                Section {
                    Button {
                        Task { await sendFeedback() }
                    } label: {
                        HStack {
                            Spacer()
                            if isSubmitting {
                                ProgressView()
                            } else {
                                Text("feedback.submit.button")
                                    .fontWeight(.bold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(!canSubmit)
                }
            }
            .navigationTitle("feedback.nav_title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("feedback.cancel.button") {
                        dismiss()
                    }
                    .disabled(isSubmitting)
                }
            }
            .alert("feedback.success.title", isPresented: $showSuccessAlert) {
                Button("common.done") {
                    dismiss()
                }
            } message: {
                Text("feedback.success.message")
            }
        }
    }

    @MainActor
    private func sendFeedback() async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            try await service.submit(category: category, message: message)
            showSuccessAlert = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
