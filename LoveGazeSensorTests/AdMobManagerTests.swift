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
        XCTAssertEqual(
            AdMobConfig.activeRewardedAdUnitID,
            AdMobConfig.testRewardedAdUnitID,
            "DEBUGビルドではGoogle公式のテストリワード広告ユニットIDを使用すること"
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
        XCTAssertEqual(
            appID,
            "ca-app-pub-4261439423960578~4304155517",
            "Info.plist に本番の GADApplicationIdentifier が設定されていること"
        )
        XCTAssertEqual(
            AdMobConfig.productionBannerAdUnitID,
            "ca-app-pub-4261439423960578/6452193749",
            "本番バナー広告ユニットIDが設定されていること"
        )
        XCTAssertEqual(
            AdMobConfig.productionRewardedAdUnitID,
            "ca-app-pub-4261439423960578/8982640232",
            "本番リワード広告ユニットIDが設定されていること"
        )

        let skAdItems = info?["SKAdNetworkItems"] as? [[String: String]]
        XCTAssertNotNil(skAdItems, "Info.plist に SKAdNetworkItems が設定されていること")
        let identifiers = skAdItems?.compactMap { $0["SKAdNetworkIdentifier"] } ?? []
        XCTAssertTrue(
            identifiers.contains("cstr6suwn9.skadnetwork"),
            "Google AdMob 必須の SKAdNetworkIdentifier (cstr6suwn9.skadnetwork) が含まれていること"
        )
    }
}
