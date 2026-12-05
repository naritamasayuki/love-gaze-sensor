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
}
