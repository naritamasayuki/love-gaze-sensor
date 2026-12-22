import Foundation
import os

/// FormSubmit を利用した完全匿名フィードバック送信サービス
/// 氏名・メールアドレス・顔データ・位置情報等の個人情報は一切送信しない
struct AnonymousFeedbackService {
    /// FormSubmit Ajax エンドポイント
    static let endpointURL = URL(string: "https://formsubmit.co/ajax/doronko.narunaru@gmail.com")!
    /// メッセージ最大文字数
    static let maxMessageLength = 1000

    /// フィードバック種別
    enum Category: String, CaseIterable, Identifiable {
        case featureRequest = "feature_request"
        case bugReport = "bug_report"
        case other = "other"

        var id: String { rawValue }

        /// 画面表示用のローカライズ済みラベル
        var localizedLabel: String {
            switch self {
            case .featureRequest:
                return String(localized: "feedback.category.feature")
            case .bugReport:
                return String(localized: "feedback.category.bug")
            case .other:
                return String(localized: "feedback.category.other")
            }
        }

        /// 送信ペイロード用の識別名（管理者メールで把握しやすい表記）
        var payloadLabel: String {
            switch self {
            case .featureRequest:
                return "機能要望 (Feature Request)"
            case .bugReport:
                return "不具合報告 (Bug Report)"
            case .other:
                return "その他 (Other)"
            }
        }
    }

    /// 送信時のエラー種別
    enum FeedbackError: LocalizedError, Equatable {
        case emptyMessage
        case messageTooLong(maxLength: Int)
        case invalidResponse
        case serverError(statusCode: Int)
        case networkError(String)

        var errorDescription: String? {
            switch self {
            case .emptyMessage:
                return String(localized: "feedback.error.empty")
            case .messageTooLong:
                return String(localized: "feedback.error.too_long")
            case .invalidResponse, .serverError:
                return String(localized: "feedback.error.server")
            case .networkError:
                return String(localized: "feedback.error.network")
            }
        }
    }

    /// 送信ペイロード構造体（個人情報を含めない最小構成）
    struct Payload: Codable, Equatable {
        let _subject: String
        let app_name: String
        let app_version: String
        let os_version: String
        let category: String
        let message: String
    }

    typealias Transport = (URLRequest) async throws -> (Data, URLResponse)

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.antigravity.lovegazesensor",
        category: "AnonymousFeedbackService"
    )

    private let transport: Transport
    private let appVersionProvider: () -> String
    private let osVersionProvider: () -> String

    init(
        transport: @escaping Transport = { request in
            try await URLSession.shared.data(for: request)
        },
        appVersionProvider: @escaping () -> String = {
            let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
            let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
            return "\(short) (\(build))"
        },
        osVersionProvider: @escaping () -> String = {
            let version = ProcessInfo.processInfo.operatingSystemVersion
            return "iOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        }
    ) {
        self.transport = transport
        self.appVersionProvider = appVersionProvider
        self.osVersionProvider = osVersionProvider
    }

    /// 入力内容を検証して送信ペイロードを構築する
    func makePayload(category: Category, rawMessage: String) throws -> Payload {
        let trimmed = rawMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw FeedbackError.emptyMessage
        }
        guard trimmed.count <= Self.maxMessageLength else {
            throw FeedbackError.messageTooLong(maxLength: Self.maxMessageLength)
        }
        return Payload(
            _subject: "【恋の視線センサー】匿名フィードバック (\(category.payloadLabel))",
            app_name: "恋の視線センサー (Love Gaze Sensor)",
            app_version: appVersionProvider(),
            os_version: osVersionProvider(),
            category: category.payloadLabel,
            message: trimmed
        )
    }

    /// FormSubmit Ajax API へ匿名フィードバックを送信する
    func submit(category: Category, message: String) async throws {
        let payload = try makePayload(category: category, rawMessage: message)

        var request = URLRequest(url: Self.endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(payload)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport(request)
        } catch let error as FeedbackError {
            throw error
        } catch {
            Self.logger.error("匿名フィードバック送信通信エラー: \(error.localizedDescription, privacy: .public)")
            throw FeedbackError.networkError(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            Self.logger.error("匿名フィードバック応答が HTTPURLResponse ではありません")
            throw FeedbackError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let bodyPreview = String(data: data.prefix(200), encoding: .utf8) ?? ""
            Self.logger.error("匿名フィードバック送信 HTTP エラー: \(httpResponse.statusCode) \(bodyPreview, privacy: .public)")
            throw FeedbackError.serverError(statusCode: httpResponse.statusCode)
        }

        Self.logger.info("匿名フィードバック送信成功 (category: \(category.rawValue, privacy: .public))")
    }
}
