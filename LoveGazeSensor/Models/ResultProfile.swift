import SwiftUI

/// 視線診断の結果プロフィール（称号・解説・アドバイス）
enum ResultProfile: String, CaseIterable, Equatable {
    case eyeDevastator     // 86点〜100点：凄まじい好意、または魔眼
    case sweetLockOn       // 66点〜85点：お互い意識しまくり、本気の好意
    case curiousSight      // 41点〜65点：ちょっと気になってる、隠れ片思い
    case shynessEscape     // 21点〜40点：照れて見られない、またはスルー
    case ultraIndifference // 0点〜20点：一切興味なし、または気まずい

    /// 称号（ローカライズ済み）
    var title: String {
        switch self {
        case .eyeDevastator:
            return String(localized: "profile.eye_devastator.title")
        case .sweetLockOn:
            return String(localized: "profile.sweet_lock_on.title")
        case .curiousSight:
            return String(localized: "profile.curious_sight.title")
        case .shynessEscape:
            return String(localized: "profile.shyness_escape.title")
        case .ultraIndifference:
            return String(localized: "profile.ultra_indifference.title")
        }
    }

    /// 称号に対応するバッジカラー
    var badgeColor: Color {
        switch self {
        case .eyeDevastator:     return .purple
        case .sweetLockOn:       return .pink
        case .curiousSight:      return .yellow
        case .shynessEscape:     return .cyan
        case .ultraIndifference: return .gray
        }
    }

    /// 診断結果の説明文（ローカライズ済み）
    var description: String {
        switch self {
        case .eyeDevastator:
            return String(localized: "profile.eye_devastator.description")
        case .sweetLockOn:
            return String(localized: "profile.sweet_lock_on.description")
        case .curiousSight:
            return String(localized: "profile.curious_sight.description")
        case .shynessEscape:
            return String(localized: "profile.shyness_escape.description")
        case .ultraIndifference:
            return String(localized: "profile.ultra_indifference.description")
        }
    }

    /// 恋愛アドバイス（ローカライズ済み）
    var advice: String {
        switch self {
        case .eyeDevastator:
            return String(localized: "profile.eye_devastator.advice")
        case .sweetLockOn:
            return String(localized: "profile.sweet_lock_on.advice")
        case .curiousSight:
            return String(localized: "profile.curious_sight.advice")
        case .shynessEscape:
            return String(localized: "profile.shyness_escape.advice")
        case .ultraIndifference:
            return String(localized: "profile.ultra_indifference.advice")
        }
    }

    /// SNSシェア用ハッシュタグ（ローカライズ済み）
    var shareHashtags: String {
        String(localized: "share.hashtags")
    }

    /// スコア（0〜100）から対応するプロフィールを判定する
    static func determine(from score: Int) -> ResultProfile {
        switch score {
        case 86...100: return .eyeDevastator
        case 66...85:  return .sweetLockOn
        case 41...65:  return .curiousSight
        case 21...40:  return .shynessEscape
        default:       return .ultraIndifference
        }
    }

    /// SNSシェア用の整形済みテキストを生成する
    func makeShareText(score: Int) -> String {
        String(
            format: String(localized: "share.message_template"),
            score,
            title,
            shareHashtags
        )
    }
}
