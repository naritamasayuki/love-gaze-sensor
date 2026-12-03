import XCTest
import UIKit
@testable import LoveGazeSensor

final class PhotoGazeAnalyzerTests: XCTestCase {
    func testCalculateEyeContactRatioDirectGaze() {
        let ratio = PhotoGazeAnalyzer.calculateEyeContactRatio(
            yawRadians: 0.0,
            pitchRadians: 0.0,
            pupilCenterScore: 1.0
        )
        XCTAssertEqual(ratio, 1.0, accuracy: 0.001)
    }

    func testCalculateEyeContactRatioLookingAway() {
        let ratio = PhotoGazeAnalyzer.calculateEyeContactRatio(
            yawRadians: Double.pi / 4.0,
            pitchRadians: Double.pi / 4.0,
            pupilCenterScore: 0.0
        )
        XCTAssertEqual(ratio, 0.0, accuracy: 0.001)
    }

    func testCalculateEyeContactRatioWithoutPupilScoreUsesHeadPose() {
        let ratio = PhotoGazeAnalyzer.calculateEyeContactRatio(
            yawRadians: 0.0,
            pitchRadians: 0.0,
            pupilCenterScore: nil
        )
        XCTAssertEqual(ratio, 1.0, accuracy: 0.001)
    }

    func testAnalyzeBlankImageThrowsNoFaceDetected() async {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100))
        let blankImage = renderer.image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }

        do {
            _ = try await PhotoGazeAnalyzer.analyze(image: blankImage)
            XCTFail("顔のない画像では noFaceDetected エラーが発生するべきです")
        } catch let error as PhotoGazeError {
            XCTAssertEqual(error, .noFaceDetected)
        } catch {
            XCTFail("予期しないエラー: \(error)")
        }
    }

    func testImageOrientationMapping() {
        XCTAssertEqual(PhotoGazeAnalyzer.cgImagePropertyOrientation(from: .up), .up)
        XCTAssertEqual(PhotoGazeAnalyzer.cgImagePropertyOrientation(from: .right), .right)
        XCTAssertEqual(PhotoGazeAnalyzer.cgImagePropertyOrientation(from: .leftMirrored), .leftMirrored)
    }
}
