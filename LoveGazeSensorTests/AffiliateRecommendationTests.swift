import XCTest
@testable import LoveGazeSensor

final class AffiliateRecommendationTests: XCTestCase {
    func testJapaneseLocaleGeneratesAmazonJpUrlWithAssociateTag() {
        let jaLocale = Locale(identifier: "ja_JP")
        for profile in ResultProfile.allCases {
            let rec = AffiliateRecommendation.make(for: profile, locale: jaLocale)
            guard let url = rec.destinationURL,
                  let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                XCTFail("URL生成に失敗しました: \(profile)")
                continue
            }
            XCTAssertEqual(components.scheme, "https")
            XCTAssertEqual(components.host, "www.amazon.co.jp")
            XCTAssertEqual(components.path, "/s")

            let tagItem = components.queryItems?.first(where: { $0.name == "tag" })
            XCTAssertEqual(tagItem?.value, "shirokumacamp-22")

            let keywordItem = components.queryItems?.first(where: { $0.name == "k" })
            XCTAssertFalse((keywordItem?.value ?? "").isEmpty)
        }
    }

    func testEnglishLocaleGeneratesAmazonComUrlWithoutJapanTag() {
        let enLocale = Locale(identifier: "en_US")
        let rec = AffiliateRecommendation.make(for: .sweetLockOn, locale: enLocale)
        guard let url = rec.destinationURL,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            XCTFail("URL生成に失敗しました")
            return
        }
        XCTAssertEqual(components.host, "www.amazon.com")
        XCTAssertNil(components.queryItems?.first(where: { $0.name == "tag" }))
    }
}
