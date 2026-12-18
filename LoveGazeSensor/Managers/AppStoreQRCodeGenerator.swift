import UIKit
import CoreImage.CIFilterBuiltins

/// App Store ダウンロードページ用の QR コード画像を生成するユーティリティ
enum AppStoreQRCodeGenerator {
    /// 「恋の視線センサー」の App Store URL
    static let appStoreURLString = "https://apps.apple.com/jp/app/id6841908731"

    /// 指定した URL 文字列から高コントラストな QR コード画像を生成する
    static func generate(from urlString: String = appStoreURLString, size: CGFloat = 160) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        guard let data = urlString.data(using: .utf8) else { return nil }
        filter.message = data
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let extent = outputImage.extent
        guard extent.width > 0, extent.height > 0 else { return nil }

        let scaleX = size / extent.width
        let scaleY = size / extent.height
        let transformed = outputImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

        guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
