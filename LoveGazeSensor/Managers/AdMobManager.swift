import Foundation
import AppTrackingTransparency
import GoogleMobileAds
import os

/// Google AdMob の広告ユニット設定（DEBUG では Google 公式テスト ID を使用）
enum AdMobConfig {
    /// Google 公式 iOS テスト用アダプティブバナー広告ユニット ID
    static let testBannerAdUnitID = "ca-app-pub-3940256099942544/2435281174"

    /// 本番用バナー広告ユニット ID（AdMob 管理画面で発行した ID を設定）
    /// ※ 発行前はテスト ID をフォールバックとして使用
    static let productionBannerAdUnitID = "ca-app-pub-3940256099942544/2435281174"

    /// 現在のビルド構成に応じたバナー広告ユニット ID
    static var activeBannerAdUnitID: String {
        #if DEBUG
        return testBannerAdUnitID
        #else
        return productionBannerAdUnitID
        #endif
    }

    /// プレミアム状態に応じて広告を表示すべきかを判定する
    static func shouldShowAds(isPremium: Bool) -> Bool {
        !isPremium
    }
}

/// Google Mobile Ads SDK の初期化および ATT（App Tracking Transparency）許可管理を行うマネージャー
@MainActor
final class AdMobManager: ObservableObject {
    static let shared = AdMobManager()

    @Published private(set) var isSDKStarted = false

    private var hasRequestedTracking = false
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor",
        category: "AdMobManager"
    )

    private init() {}

    /// ユニットテスト実行中かどうかを判定する
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// ATT トラッキング許可をリクエストした上で Google Mobile Ads SDK を起動する
    func requestTrackingAndStartAds() {
        guard !Self.isRunningTests else { return }
        guard !hasRequestedTracking else { return }
        hasRequestedTracking = true

        Task {
            // 画面描画が完了してから ATT ダイアログを表示するためわずかに待機
            try? await Task.sleep(nanoseconds: 600_000_000)

            let currentStatus = ATTrackingManager.trackingAuthorizationStatus
            if currentStatus == .notDetermined {
                let status = await ATTrackingManager.requestTrackingAuthorization()
                logger.info("ATT トラッキング許可結果: \(status.rawValue, privacy: .public)")
            }

            await startMobileAdsSDK()
        }
    }

    /// Google Mobile Ads SDK を初期化する（重複起動防止付き）
    private func startMobileAdsSDK() async {
        guard !isSDKStarted else { return }
        let status = await MobileAds.shared.start()
        isSDKStarted = true
        logger.info("Google Mobile Ads SDK 起動完了（アダプター数: \(status.adapterStatusesByClassName.count, privacy: .public)）")
    }
}
