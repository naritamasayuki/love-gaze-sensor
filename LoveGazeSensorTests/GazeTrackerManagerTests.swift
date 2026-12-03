import XCTest
@testable import LoveGazeSensor

final class GazeTrackerManagerTests: XCTestCase {
    func testEyeOpenPercentageCalculation() {
        let manager = GazeTrackerManager()

        manager.leftEyeBlink = 0.0
        manager.rightEyeBlink = 0.0
        XCTAssertEqual(manager.eyeOpenPercentage, 100.0, accuracy: 0.01)

        manager.leftEyeBlink = 1.0
        manager.rightEyeBlink = 1.0
        XCTAssertEqual(manager.eyeOpenPercentage, 0.0, accuracy: 0.01)

        manager.leftEyeBlink = 0.0
        manager.rightEyeBlink = 1.0
        XCTAssertEqual(manager.eyeOpenPercentage, 50.0, accuracy: 0.01)
    }

    func testDemoDiagnosisStartAndReset() {
        let manager = GazeTrackerManager()
        manager.startDiagnosis(demo: true)

        XCTAssertTrue(manager.isDiagnosing)
        XCTAssertTrue(manager.isDemoMode)
        XCTAssertTrue(manager.isFaceDetected)
        XCTAssertFalse(manager.isFinished)

        manager.resetDiagnosis()

        XCTAssertFalse(manager.isDiagnosing)
        XCTAssertFalse(manager.isDemoMode)
        XCTAssertFalse(manager.isFaceDetected)
        XCTAssertEqual(manager.captureProgress, 0.0)
        XCTAssertEqual(manager.gazeDuration, 0.0)
    }
}
