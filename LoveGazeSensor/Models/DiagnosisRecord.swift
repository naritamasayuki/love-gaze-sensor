import Foundation
import os

/// 診断モード種別
enum DiagnosisMode: String, Codable {
    case liveAR
    case demo
    case photo

    var localizedLabel: String {
        switch self {
        case .liveAR: return String(localized: "history.mode.live_ar")
        case .demo:   return String(localized: "history.mode.demo")
        case .photo:  return String(localized: "history.mode.photo")
        }
    }
}

/// 1回分の視線診断履歴レコード
struct DiagnosisRecord: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let score: Int
    let profileRawValue: String
    let mode: DiagnosisMode

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        score: Int,
        profile: ResultProfile,
        mode: DiagnosisMode
    ) {
        self.id = id
        self.date = date
        self.score = score
        self.profileRawValue = profile.rawValue
        self.mode = mode
    }

    var profile: ResultProfile {
        ResultProfile(rawValue: profileRawValue) ?? ResultProfile.determine(from: score)
    }
}

/// 診断履歴の永続化を管理するストア（無料版: 最大5件 / プレミアム: 最大100件）
final class DiagnosisHistoryStore: ObservableObject {
    static let freeLimit = 5
    static let premiumLimit = 100

    @Published private(set) var records: [DiagnosisRecord] = []

    private let userDefaults: UserDefaults
    private let storageKey: String
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor",
        category: "DiagnosisHistoryStore"
    )

    init(userDefaults: UserDefaults = .standard, storageKey: String = "love_gaze_history_v1") {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        load()
    }

    /// 診断結果を先頭に追加し、プラン上限に合わせてトリミング・保存する
    func add(score: Int, profile: ResultProfile, mode: DiagnosisMode, isPremium: Bool) {
        let newRecord = DiagnosisRecord(score: score, profile: profile, mode: mode)
        records.insert(newRecord, at: 0)
        let limit = isPremium ? Self.premiumLimit : Self.freeLimit
        if records.count > limit {
            records = Array(records.prefix(limit))
        }
        save()
    }

    /// 全履歴を削除する
    func clearAll() {
        records = []
        save()
    }

    private func load() {
        guard let data = userDefaults.data(forKey: storageKey) else { return }
        do {
            records = try JSONDecoder().decode([DiagnosisRecord].self, from: data)
        } catch {
            logger.error("診断履歴の読み込みに失敗しました: \(error.localizedDescription, privacy: .public)")
            records = []
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(records)
            userDefaults.set(data, forKey: storageKey)
        } catch {
            logger.error("診断履歴の保存に失敗しました: \(error.localizedDescription, privacy: .public)")
        }
    }
}
