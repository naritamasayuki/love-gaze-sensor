import XCTest
@testable import LoveGazeSensor

final class GazeTrackerManagerTests: XCTestCase {
    func testEyeOpenPercentageReturnsNilWhenNoFaceDetected() {
        let manager = GazeTrackerManager()
        manager.isFaceDetected = false
        manager.leftEyeBlink = 0.0
        manager.rightEyeBlink = 0.0

        XCTAssertNil(
            manager.eyeOpenPercentage,
            "顔が未検出の場合は瞬きシンクロ率を nil にし、誤検出表示を防ぐこと"
        )
    }

    func testEyeOpenPercentageCalculationWhenFaceDetected() {
        let manager = GazeTrackerManager()
        manager.isFaceDetected = true

        manager.leftEyeBlink = 0.0
        manager.rightEyeBlink = 0.0
        XCTAssertEqual(manager.eyeOpenPercentage ?? -1, 100.0, accuracy: 0.01)

        manager.leftEyeBlink = 1.0
        manager.rightEyeBlink = 1.0
        XCTAssertEqual(manager.eyeOpenPercentage ?? -1, 0.0, accuracy: 0.01)

        manager.leftEyeBlink = 0.0
        manager.rightEyeBlink = 1.0
        XCTAssertEqual(manager.eyeOpenPercentage ?? -1, 50.0, accuracy: 0.01)
    }

    func testStartDiagnosisFailsSafelyWithoutDetectedFace() {
        let manager = GazeTrackerManager()
        manager.isFaceDetected = false
        manager.startDiagnosis()

        XCTAssertFalse(manager.isDiagnosing, "顔未検出時は計測を開始しないこと")
        XCTAssertFalse(manager.isFaceDetected, "顔未検出時に偽の顔検出状態にしないこと")
        XCTAssertFalse(manager.isFinished)
        XCTAssertNotNil(manager.errorMessage)
    }

    func testStartAndResetDiagnosisWhenFaceDetected() {
        let manager = GazeTrackerManager()
        manager.isFaceDetected = true
        manager.startDiagnosis()

        XCTAssertTrue(manager.isDiagnosing)
        XCTAssertFalse(manager.isFinished)

        manager.resetDiagnosis()

        XCTAssertFalse(manager.isDiagnosing)
        XCTAssertEqual(manager.captureProgress, 0.0)
        XCTAssertEqual(manager.gazeDuration, 0.0)
    }

    func testClearFaceDetectionStateResetsAllFaceMetrics() {
        let manager = GazeTrackerManager()
        manager.isFaceDetected = true
        manager.isLookingAtScreen = true
        manager.leftEyeBlink = 0.4
        manager.rightEyeBlink = 0.5

        manager.clearFaceDetectionState()

        XCTAssertFalse(manager.isFaceDetected)
        XCTAssertFalse(manager.isLookingAtScreen)
        XCTAssertEqual(manager.leftEyeBlink, 0.0)
        XCTAssertEqual(manager.rightEyeBlink, 0.0)
        XCTAssertNil(manager.eyeOpenPercentage)
    }

    func testExpireStaleFaceDetectionClearsWhenNoTrackingTimestamp() {
        let manager = GazeTrackerManager()
        manager.isFaceDetected = true
        manager.isLookingAtScreen = true

        let expired = manager.expireStaleFaceDetectionIfNeeded(now: 100.0)

        XCTAssertTrue(expired, "トラッキング更新がない場合は顔検出状態をクリアすること")
        XCTAssertFalse(manager.isFaceDetected)
        XCTAssertFalse(manager.isLookingAtScreen)
    }
}
