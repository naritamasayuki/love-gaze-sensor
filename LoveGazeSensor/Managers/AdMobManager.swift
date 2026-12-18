import Foundation
import AppTrackingTransparency
import GoogleMobileAds
import UIKit
import os

/// Google AdMob の広告ユニット設定（DEBUG では Google 公式テスト ID を使用）
enum AdMobConfig {
    /// Google 公式 iOS テスト用アダプティブバナー広告ユニット ID
    static let testBannerAdUnitID = "ca-app-pub-3940256099942544/2435281174"

    /// 本番用バナー広告ユニット ID（AdMob 管理画面で発行済み）
    static let productionBannerAdUnitID = "ca-app-pub-4261439423960578/6452193749"

    /// Google 公式 iOS テスト用リワード広告ユニット ID
    static let testRewardedAdUnitID = "ca-app-pub-3940256099942544/1712485313"

    /// 本番用リワード広告ユニット ID（AdMob 管理画面で発行後に差し替え）
    static let productionRewardedAdUnitID = "ca-app-pub-3940256099942544/1712485313"

    /// 現在のビルド構成に応じたバナー広告ユニット ID
    static var activeBannerAdUnitID: String {
        #if DEBUG
        return testBannerAdUnitID
        #else
        return productionBannerAdUnitID
        #endif
    }

    /// 現在のビルド構成に応じたリワード広告ユニット ID
    static var activeRewardedAdUnitID: String {
        #if DEBUG
        return testRewardedAdUnitID
        #else
        return productionRewardedAdUnitID
        #endif
    }

    /// プレミアム状態に応じて広告を表示すべきかを判定する
    static func shouldShowAds(isPremium: Bool) -> Bool {
        !isPremium
    }
}

/// Google Mobile Ads SDK の初期化・ATT 許可管理・リワード広告管理を行うマネージャー
@MainActor
final class AdMobManager: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = AdMobManager()

    @Published private(set) var isSDKStarted = false
    @Published private(set) var isRewardedAdReady = false
    @Published private(set) var isLoadingRewardedAd = false

    private var hasRequestedTracking = false
    private var rewardedAd: RewardedAd?
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor",
        category: "AdMobManager"
    )

    private override init() {
        super.init()
    }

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
        await loadRewardedAd()
    }

    /// リワード広告を事前ロードする
    func loadRewardedAd() async {
        guard !Self.isRunningTests else { return }
        guard isSDKStarted else { return }
        guard !isLoadingRewardedAd, rewardedAd == nil else { return }

        isLoadingRewardedAd = true
        defer { isLoadingRewardedAd = false }

        do {
            let ad = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<RewardedAd, Error>) in
                RewardedAd.load(with: AdMobConfig.activeRewardedAdUnitID, request: Request()) { ad, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else if let ad {
                        continuation.resume(returning: ad)
                    } else {
                        continuation.resume(throwing: NSError(domain: "AdMobManager", code: -1))
                    }
                }
            }
            ad.fullScreenContentDelegate = self
            self.rewardedAd = ad
            self.isRewardedAdReady = true
            logger.info("リワード広告の事前ロードに成功しました")
        } catch {
            self.rewardedAd = nil
            self.isRewardedAdReady = false
            logger.error("リワード広告のロードに失敗しました: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// リワード広告を表示し、視聴完了時に報酬ハンドラーを実行する
    func presentRewardedAd(
        onRewardEarned: @escaping () -> Void,
        onFailure: @escaping (String) -> Void
    ) {
        Task {
            if !isSDKStarted {
                await startMobileAdsSDK()
            }
            if rewardedAd == nil {
                await loadRewardedAd()
            }
            guard let ad = rewardedAd else {
                onFailure(String(localized: "ad.rewarded.unavailable"))
                return
            }

            let rootVC = Self.topViewController()
            ad.present(from: rootVC) { [weak self] in
                Task { @MainActor in
                    self?.logger.info("リワード広告の報酬を獲得しました")
                    onRewardEarned()
                }
            }
        }
    }

    private static func topViewController() -> UIViewController? {
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
        var top = root
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }

    // MARK: - FullScreenContentDelegate

    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in
            self.rewardedAd = nil
            self.isRewardedAdReady = false
            await self.loadRewardedAd()
        }
    }

    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in
            self.logger.error("リワード広告の表示に失敗しました: \(error.localizedDescription, privacy: .public)")
            self.rewardedAd = nil
            self.isRewardedAdReady = false
            await self.loadRewardedAd()
        }
    }
}
