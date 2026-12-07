import XCTest
@testable import LoveGazeSensor

final class AdMobManagerTests: XCTestCase {
    func testDebugUsesGoogleOfficialTestBannerUnitID() {
        #if DEBUG
        XCTAssertEqual(
            AdMobConfig.activeBannerAdUnitID,
            AdMobConfig.testBannerAdUnitID,
            "DEBUGビルドではGoogle公式のテストバナー広告ユニットIDを使用すること"
        )
        #endif
    }

    func testShouldShowAdsRespectsPremiumStatus() {
        XCTAssertTrue(AdMobConfig.shouldShowAds(isPremium: false))
        XCTAssertFalse(AdMobConfig.shouldShowAds(isPremium: true))
    }

    func testInfoPlistContainsAdMobConfiguration() {
        let info = Bundle.main.infoDictionary
        let appID = info?["GADApplicationIdentifier"] as? String
        XCTAssertNotNil(appID, "Info.plist に GADApplicationIdentifier が設定されていること")
        XCTAssertTrue(appID?.hasPrefix("ca-app-pub-") == true)

        let skAdItems = info?["SKAdNetworkItems"] as? [[String: String]]
        XCTAssertNotNil(skAdItems, "Info.plist に SKAdNetworkItems が設定されていること")
        let identifiers = skAdItems?.compactMap { $0["SKAdNetworkIdentifier"] } ?? []
        XCTAssertTrue(
            identifiers.contains("cstr6suwn9.skadnetwork"),
            "Google AdMob 必須の SKAdNetworkIdentifier (cstr6suwn9.skadnetwork) が含まれていること"
        )
    }
}
