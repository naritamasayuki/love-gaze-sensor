import XCTest
import simd
@testable import LoveGazeSensor

final class GazeSensitivityTests: XCTestCase {
    func testDirectCenterGazeIsDetectedAcrossAllPresets() {
        let centerPoint = simd_float3(0.0, 0.0, 0.5)
        for preset in GazeSensitivity.allCases {
            XCTAssertTrue(GazeSensitivity.isLookingAtScreen(lookAtPoint: centerPoint, sensitivity: preset))
        }
    }

    func testAngleBasedDistanceCompensation() {
        // 距離0.5mで横ズレ0.09m -> atan2(0.09, 0.5) ≈ 0.178 rad
        // strict (0.14 rad) では false、standard (0.22 rad) / relaxed (0.32 rad) では true
        let point = simd_float3(0.09, 0.0, 0.5)
        XCTAssertFalse(GazeSensitivity.isLookingAtScreen(lookAtPoint: point, sensitivity: .strict))
        XCTAssertTrue(GazeSensitivity.isLookingAtScreen(lookAtPoint: point, sensitivity: .standard))
        XCTAssertTrue(GazeSensitivity.isLookingAtScreen(lookAtPoint: point, sensitivity: .relaxed))
    }

    func testFarOffGazeIsRejected() {
        let farOffPoint = simd_float3(0.4, 0.3, 0.5)
        for preset in GazeSensitivity.allCases {
            XCTAssertFalse(GazeSensitivity.isLookingAtScreen(lookAtPoint: farOffPoint, sensitivity: preset))
        }
    }

    func testZeroDepthDoesNotCrashAndClampsSafely() {
        let zeroDepthPoint = simd_float3(0.0, 0.0, 0.0)
        XCTAssertTrue(GazeSensitivity.isLookingAtScreen(lookAtPoint: zeroDepthPoint, sensitivity: .standard))
    }
}
