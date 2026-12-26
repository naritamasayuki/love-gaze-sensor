import SwiftUI

/// 視線診断の結果プロフィール（称号・解説・アドバイス）
enum ResultProfile: String, CaseIterable, Equatable {
    case eyeDevastator     // 86点〜100点：凄まじい好意、または魔眼
    case sweetLockOn       // 66点〜85点：お互い意識しまくり、本気の好意
    case curiousSight      // 41点〜65点：ちょっと気になってる、隠れ片思い
    case shynessEscape     // 21点〜40点：照れて見られない、またはスルー
    case ultraIndifference // 0点〜20点：一切興味なし、または気まずい

    /// ローカライズキーのプレフィックス
    private var localizationKeyPrefix: String {
        switch self {
        case .eyeDevastator:     return "profile.eye_devastator"
        case .sweetLockOn:       return "profile.sweet_lock_on"
        case .curiousSight:      return "profile.curious_sight"
        case .shynessEscape:     return "profile.shyness_escape"
        case .ultraIndifference: return "profile.ultra_indifference"
        }
    }

    /// 称号（ローカライズ済み）
    var title: String {
        NSLocalizedString("\(localizationKeyPrefix).title", comment: "")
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
        NSLocalizedString("\(localizationKeyPrefix).description", comment: "")
    }

    /// 恋愛アドバイス（ローカライズ済み）
    var advice: String {
        NSLocalizedString("\(localizationKeyPrefix).advice", comment: "")
    }

    /// リワード広告またはプレミアムプランで解放される詳しい分析（ローカライズ済み）
    var detailedAnalysis: String {
        NSLocalizedString("\(localizationKeyPrefix).detailed_analysis", comment: "")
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
