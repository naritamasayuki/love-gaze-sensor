import XCTest
@testable import LoveGazeSensor

final class ShareCardRendererTests: XCTestCase {
    @MainActor
    func testRenderProducesValidImage() {
        let image = ShareCardRenderer.render(
            score: 92,
            profile: .eyeDevastator,
            analyzedImage: nil
        )
        XCTAssertNotNil(image)
        if let image {
            XCTAssertGreaterThan(image.size.width, 0)
            XCTAssertGreaterThan(image.size.height, 0)
        }
    }

    @MainActor
    func testRenderWithPrivacyMaskModesProducesValidImages() {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64))
        let dummyPhoto = renderer.image { ctx in
            UIColor.systemPink.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }

        for mode in SharePrivacyMaskMode.allCases {
            let card = ShareCardRenderer.render(
                score: 85,
                profile: .eyeDevastator,
                analyzedImage: dummyPhoto,
                privacyMaskMode: mode
            )
            XCTAssertNotNil(card, "プライバシーモード \(mode.rawValue) でカード画像が生成できること")
        }
    }
}
