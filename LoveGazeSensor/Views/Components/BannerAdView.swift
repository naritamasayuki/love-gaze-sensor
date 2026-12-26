import SwiftUI
import GoogleMobileAds
import os

/// プレミアムプラン未購入時のみ AdMob アダプティブバナー広告を表示するコンテナビュー
struct AdBannerContainerView: View {
    let isPremium: Bool
    @ObservedObject private var adMobManager = AdMobManager.shared
    @State private var adHeight: CGFloat = 50
    @State private var isAdLoaded = false

    var body: some View {
        if AdMobConfig.shouldShowAds(isPremium: isPremium) {
            GeometryReader { geometry in
                let width = max(geometry.size.width, 320)
                BannerAdRepresentable(
                    adUnitID: AdMobConfig.activeBannerAdUnitID,
                    width: width,
                    isSDKStarted: adMobManager.isSDKStarted,
                    adHeight: $adHeight,
                    isAdLoaded: $isAdLoaded
                )
                .frame(width: width, height: adHeight)
            }
            .frame(height: isAdLoaded ? adHeight : 50)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
        }
    }
}

/// Google Mobile Ads SDK v13 の `BannerView` を SwiftUI で扱うラッパー
private struct BannerAdRepresentable: UIViewRepresentable {
    let adUnitID: String
    let width: CGFloat
    let isSDKStarted: Bool
    @Binding var adHeight: CGFloat
    @Binding var isAdLoaded: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(adHeight: $adHeight, isAdLoaded: $isAdLoaded)
    }

    func makeUIView(context: Context) -> BannerView {
        let adSize = currentOrientationAnchoredAdaptiveBanner(width: width)
        let bannerView = BannerView(adSize: adSize)
        bannerView.adUnitID = adUnitID
        bannerView.delegate = context.coordinator
        bannerView.rootViewController = Self.topViewController()
        // SDK 起動＆ATT 確定後にのみ初回ロードを実行して一致率低下を防ぐ
        if isSDKStarted && !AdMobManager.isRunningTests {
            context.coordinator.requestAdIfNeeded(on: bannerView)
        }
        return bannerView
    }

    func updateUIView(_ uiView: BannerView, context: Context) {
        if uiView.rootViewController == nil {
            uiView.rootViewController = Self.topViewController()
        }
        if isSDKStarted && !AdMobManager.isRunningTests {
            context.coordinator.requestAdIfNeeded(on: uiView)
        }
    }

    /// 現在のアクティブウィンドウから最上位の UIViewController を取得する
    private static func topViewController() -> UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        @Binding var adHeight: CGFloat
        @Binding var isAdLoaded: Bool

        private var hasRequestedAd = false
        private var retryCount = 0
        private let maxRetries = 2
        private let logger = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor",
            category: "BannerAdView"
        )

        init(adHeight: Binding<CGFloat>, isAdLoaded: Binding<Bool>) {
            _adHeight = adHeight
            _isAdLoaded = isAdLoaded
        }

        func requestAdIfNeeded(on bannerView: BannerView) {
            guard !hasRequestedAd else { return }
            hasRequestedAd = true
            bannerView.load(Request())
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            retryCount = 0
            let loadedHeight = bannerView.adSize.size.height
            DispatchQueue.main.async {
                if loadedHeight > 0 {
                    self.adHeight = loadedHeight
                }
                self.isAdLoaded = true
            }
            logger.info("バナー広告の読み込みに成功しました（高さ: \(loadedHeight, privacy: .public)pt）")
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            logger.error("バナー広告の読み込みに失敗しました: \(error.localizedDescription, privacy: .public)")
            guard retryCount < maxRetries else { return }
            retryCount += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak bannerView] in
                guard let bannerView else { return }
                bannerView.load(Request())
            }
        }
    }
}
