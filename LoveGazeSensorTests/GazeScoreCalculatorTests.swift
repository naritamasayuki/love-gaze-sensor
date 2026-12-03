import XCTest
@testable import LoveGazeSensor

final class GazeScoreCalculatorTests: XCTestCase {
    func testZeroGazeDurationReturnsLuckFactorOnly() {
        let score = GazeScoreCalculator.calculateScore(gazeDuration: 0.0, totalDuration: 5.0, luckFactor: 15)
        XCTAssertEqual(score, 15)
    }

    func testFullGazeDurationAddsMaximumBaseScore() {
        let score = GazeScoreCalculator.calculateScore(gazeDuration: 5.0, totalDuration: 5.0, luckFactor: 20)
        XCTAssertEqual(score, 90)
    }

    func testScoreIsClampedToHundred() {
        let score = GazeScoreCalculator.calculateScore(gazeDuration: 5.0, totalDuration: 5.0, luckFactor: 35)
        XCTAssertEqual(score, 100)
    }

    func testNegativeGazeDurationIsClampedToZero() {
        let score = GazeScoreCalculator.calculateScore(gazeDuration: -2.0, totalDuration: 5.0, luckFactor: 10)
        XCTAssertEqual(score, 10)
    }

    func testOverDurationIsClampedToTotalDuration() {
        let score = GazeScoreCalculator.calculateScore(gazeDuration: 10.0, totalDuration: 5.0, luckFactor: 10)
        XCTAssertEqual(score, 80)
    }

    func testZeroTotalDurationFallsBackSafely() {
        let score = GazeScoreCalculator.calculateScore(gazeDuration: 3.0, totalDuration: 0.0, luckFactor: 25)
        XCTAssertEqual(score, 25)
    }
}
