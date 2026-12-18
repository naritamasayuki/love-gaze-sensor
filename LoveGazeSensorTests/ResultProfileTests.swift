import XCTest
@testable import LoveGazeSensor

final class ResultProfileTests: XCTestCase {
    func testDetermineProfileBoundaries() {
        XCTAssertEqual(ResultProfile.determine(from: 0), .ultraIndifference)
        XCTAssertEqual(ResultProfile.determine(from: 20), .ultraIndifference)
        XCTAssertEqual(ResultProfile.determine(from: 21), .shynessEscape)
        XCTAssertEqual(ResultProfile.determine(from: 40), .shynessEscape)
        XCTAssertEqual(ResultProfile.determine(from: 41), .curiousSight)
        XCTAssertEqual(ResultProfile.determine(from: 65), .curiousSight)
        XCTAssertEqual(ResultProfile.determine(from: 66), .sweetLockOn)
        XCTAssertEqual(ResultProfile.determine(from: 85), .sweetLockOn)
        XCTAssertEqual(ResultProfile.determine(from: 86), .eyeDevastator)
        XCTAssertEqual(ResultProfile.determine(from: 100), .eyeDevastator)
    }

    func testAllProfilesHaveLocalizedStrings() {
        for profile in ResultProfile.allCases {
            XCTAssertFalse(profile.title.isEmpty)
            XCTAssertFalse(profile.title.hasPrefix("profile."))
            XCTAssertFalse(profile.description.isEmpty)
            XCTAssertFalse(profile.description.hasPrefix("profile."))
            XCTAssertFalse(profile.advice.isEmpty)
            XCTAssertFalse(profile.advice.hasPrefix("profile."))
            XCTAssertFalse(profile.detailedAnalysis.isEmpty)
            XCTAssertFalse(profile.detailedAnalysis.hasPrefix("profile."))
            XCTAssertFalse(profile.shareHashtags.isEmpty)
            XCTAssertFalse(profile.shareHashtags.hasPrefix("share."))

            let shareText = profile.makeShareText(score: 88)
            XCTAssertTrue(shareText.contains("88%"))
            XCTAssertTrue(shareText.contains(profile.title))
        }
    }
}
