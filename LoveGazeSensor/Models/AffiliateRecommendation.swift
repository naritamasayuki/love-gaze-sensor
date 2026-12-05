import Foundation

/// 診断結果に応じたおすすめ関連グッズ（Amazon アソシエイト / PR 表記）
struct AffiliateRecommendation: Equatable {
    /// 開発方針セクション9で定められた共通 Amazon アソシエイト ID（日本）
    static let japanAssociateTag = "shirokumacamp-22"

    let title: String
    let subtitle: String
    let searchKeyword: String
    let destinationURL: URL?

    /// 診断プロフィールとロケールから安全な Amazon 検索 URL を生成する
    static func make(
        for profile: ResultProfile,
        locale: Locale = .current
    ) -> AffiliateRecommendation {
        let isJapan = isJapaneseLocale(locale)
        let titleKey: String
        let subtitleKey: String
        let keyword: String

        switch profile {
        case .eyeDevastator:
            titleKey = "affiliate.eye_devastator.title"
            subtitleKey = "affiliate.eye_devastator.subtitle"
            keyword = isJapan ? "アイケア 目元 リラックス グッズ" : "eye care relaxing mask"
        case .sweetLockOn:
            titleKey = "affiliate.sweet_lock_on.title"
            subtitleKey = "affiliate.sweet_lock_on.subtitle"
            keyword = isJapan ? "デート 香水 人気 フレグランス" : "popular date perfume fragrance"
        case .curiousSight:
            titleKey = "affiliate.curious_sight.title"
            subtitleKey = "affiliate.curious_sight.subtitle"
            keyword = isJapan ? "パーティーゲーム カードゲーム 盛り上がる" : "fun party card game"
        case .shynessEscape:
            titleKey = "affiliate.shyness_escape.title"
            subtitleKey = "affiliate.shyness_escape.subtitle"
            keyword = isJapan ? "恋愛 心理学 コミュニケーション 本" : "dating communication psychology book"
        case .ultraIndifference:
            titleKey = "affiliate.ultra_indifference.title"
            subtitleKey = "affiliate.ultra_indifference.subtitle"
            keyword = isJapan ? "メンズ レディース アクセサリー おしゃれ" : "stylish fashion accessories"
        }

        let url = buildAmazonSearchURL(keyword: keyword, isJapan: isJapan)
        return AffiliateRecommendation(
            title: String(localized: String.LocalizationValue(titleKey)),
            subtitle: String(localized: String.LocalizationValue(subtitleKey)),
            searchKeyword: keyword,
            destinationURL: url
        )
    }

    /// URLComponents を用いて安全な Amazon 検索 URL を構築する
    static func buildAmazonSearchURL(keyword: String, isJapan: Bool) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = isJapan ? "www.amazon.co.jp" : "www.amazon.com"
        components.path = "/s"

        var items = [URLQueryItem(name: "k", value: keyword)]
        if isJapan {
            items.append(URLQueryItem(name: "tag", value: japanAssociateTag))
        }
        components.queryItems = items
        return components.url
    }

    /// 日本語または日本リージョンか判定する
    static func isJapaneseLocale(_ locale: Locale) -> Bool {
        if locale.region?.identifier.uppercased() == "JP" {
            return true
        }
        if locale.language.languageCode?.identifier.lowercased() == "ja" {
            return true
        }
        return false
    }
}
