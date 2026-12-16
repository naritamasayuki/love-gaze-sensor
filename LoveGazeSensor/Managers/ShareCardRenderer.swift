import SwiftUI

/// SwiftUI の ImageRenderer を用いて SNS シェア用カード画像を生成するレンダラー
@MainActor
struct ShareCardRenderer {
    /// 診断結果から 1080×1350px (`scale: 2.0`) のシェア用 UIImage を生成する
    static func render(
        score: Int,
        profile: ResultProfile,
        analyzedImage: UIImage? = nil,
        privacyMaskMode: SharePrivacyMaskMode = .sticker
    ) -> UIImage? {
        let cardView = ShareResultCardView(
            score: score,
            profile: profile,
            analyzedImage: analyzedImage,
            privacyMaskMode: privacyMaskMode
        )
        let renderer = ImageRenderer(content: cardView)
        renderer.scale = 2.0
        return renderer.uiImage
    }
}
