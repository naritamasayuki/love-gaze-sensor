import SwiftUI
import StoreKit

/// 視線診断の結果詳細・SNS 画像カードシェア・関連グッズ案内（PR）を提供するモーダルビュー
struct ResultDetailView: View {
    let score: Int
    let profile: ResultProfile
    var analyzedImage: UIImage? = nil
    var isPremium: Bool = false
    var onRetry: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @AppStorage("lovegaze_result_view_count") private var resultViewCount = 0
    @ObservedObject private var adMobManager = AdMobManager.shared
    @State private var shareCardImage: UIImage?
    @State private var privacyMaskMode: SharePrivacyMaskMode = .sticker
    @State private var hasRequestedReviewThisAppear = false
    @State private var isDetailedAnalysisUnlocked = false
    @State private var isPresentingRewardedAd = false
    @State private var rewardedAdErrorMessage: String?

    private var recommendation: AffiliateRecommendation {
        AffiliateRecommendation.make(for: profile)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [Color(hex: "0D010D"), Color(hex: "1F0221")]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                Text("result.header")
                    .font(.headline)
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.top, 24)

                if let analyzedImage {
                    Image(uiImage: analyzedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 80, height: 80)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(profile.badgeColor, lineWidth: 2))
                        .shadow(color: profile.badgeColor.opacity(0.4), radius: 8)
                }

                // 点数表示
                VStack(spacing: 4) {
                    Text("\(score)%")
                        .font(.system(size: 76, weight: .black, design: .rounded))
                        .foregroundColor(profile.badgeColor)
                        .shadow(color: profile.badgeColor.opacity(0.5), radius: 15)

                    Text("result.score_label")
                        .font(.caption)
                        .foregroundColor(.gray)
                }

                // 称号の表示
                VStack(spacing: 8) {
                    Text("result.title_label")
                        .font(.caption)
                        .foregroundColor(.gray)

                    Text(profile.title)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(profile.badgeColor.opacity(0.25))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(profile.badgeColor, lineWidth: 2)
                        )
                        .cornerRadius(10)
                }
                .padding(.horizontal)

                // 診断結果の説明文・アドバイス・おすすめアイテム（PR）
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(profile.description)
                            .font(.body)
                            .foregroundColor(.white.opacity(0.9))
                            .lineSpacing(4)

                        Divider()
                            .background(Color.white.opacity(0.2))

                        Text(profile.advice)
                            .font(.subheadline)
                            .foregroundColor(.cyan)
                            .italic()

                        Divider()
                            .background(Color.white.opacity(0.2))

                        detailedAnalysisSection

                        if let url = recommendation.destinationURL {
                            affiliateCardView(url: url)
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(15)
                    .padding(.horizontal)
                }

                // SNS 画像カードシェア・リトライボタン
                VStack(spacing: 12) {
                    if analyzedImage != nil {
                        Picker("share.privacy_mask.label", selection: $privacyMaskMode) {
                            ForEach(SharePrivacyMaskMode.allCases) { mode in
                                Text(LocalizedStringKey(mode.localizedTitleKey))
                                    .tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)
                    }

                    shareButtonView
                        .padding(.horizontal)

                    Button(action: {
                        dismiss()
                        onRetry()
                    }) {
                        Text("result.retry_button")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                            .underline()
                    }
                }
                .padding(.bottom, 8)

                // プレミアム未購入時のみ結果画面下部にバナー広告を表示
                AdBannerContainerView(isPremium: isPremium)
                    .padding(.bottom, 8)
            }
        }
        .onAppear {
            if isPremium {
                isDetailedAnalysisUnlocked = true
            }
            if shareCardImage == nil {
                refreshShareCardImage()
            }
            requestReviewIfAppropriate()
        }
        .onChange(of: privacyMaskMode) { _, _ in
            refreshShareCardImage()
        }
        .alert("ad.rewarded.error_title", isPresented: Binding(
            get: { rewardedAdErrorMessage != nil },
            set: { if !$0 { rewardedAdErrorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) {
                rewardedAdErrorMessage = nil
            }
        } message: {
            Text(rewardedAdErrorMessage ?? "")
        }
    }

    private func refreshShareCardImage() {
        shareCardImage = ShareCardRenderer.render(
            score: score,
            profile: profile,
            analyzedImage: analyzedImage,
            privacyMaskMode: privacyMaskMode
        )
    }

    private func requestReviewIfAppropriate() {
        guard !hasRequestedReviewThisAppear else { return }
        hasRequestedReviewThisAppear = true
        resultViewCount += 1
        guard resultViewCount == 2 || resultViewCount == 6 else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            requestReview()
        }
    }

    // MARK: - サブビュー

    @ViewBuilder
    private var detailedAnalysisSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: (isPremium || isDetailedAnalysisUnlocked) ? "sparkles" : "lock.fill")
                    .foregroundColor(.pink)
                Text("result.detailed_analysis.title")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
            }

            if isPremium || isDetailedAnalysisUnlocked {
                Text(profile.detailedAnalysis)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.92))
                    .lineSpacing(4)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.pink.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.pink.opacity(0.35), lineWidth: 1)
                    )
                    .cornerRadius(12)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("result.detailed_analysis.locked_description")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.75))

                    Button {
                        unlockDetailedAnalysisWithRewardedAd()
                    } label: {
                        HStack(spacing: 8) {
                            if isPresentingRewardedAd || adMobManager.isLoadingRewardedAd {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "play.rectangle.fill")
                            }
                            Text("result.detailed_analysis.unlock_button")
                        }
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(colors: [.pink, .orange], startPoint: .leading, endPoint: .trailing)
                        )
                        .cornerRadius(10)
                    }
                    .disabled(isPresentingRewardedAd)
                }
                .padding(12)
                .background(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.pink.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
                .cornerRadius(12)
            }
        }
    }

    private func unlockDetailedAnalysisWithRewardedAd() {
        isPresentingRewardedAd = true
        adMobManager.presentRewardedAd(
            onRewardEarned: {
                isPresentingRewardedAd = false
                withAnimation(.easeInOut) {
                    isDetailedAnalysisUnlocked = true
                }
            },
            onFailure: { message in
                isPresentingRewardedAd = false
                rewardedAdErrorMessage = message
            }
        )
    }

    @ViewBuilder
    private var shareButtonView: some View {
        let shareText = profile.makeShareText(score: score)
        if let cardUIImage = shareCardImage {
            let swiftUIImage = Image(uiImage: cardUIImage)
            ShareLink(
                item: swiftUIImage,
                message: Text(shareText),
                preview: SharePreview(profile.title, image: swiftUIImage)
            ) {
                shareButtonLabel
            }
        } else {
            ShareLink(item: shareText) {
                shareButtonLabel
            }
        }
    }

    private var shareButtonLabel: some View {
        HStack {
            Image(systemName: "square.and.arrow.up")
            Text("result.share_button")
        }
        .font(.headline)
        .foregroundColor(.white)
        .frame(maxWidth: .infinity)
        .padding()
        .background(
            LinearGradient(colors: [.pink, .purple], startPoint: .leading, endPoint: .trailing)
        )
        .cornerRadius(12)
    }

    private func affiliateCardView(url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Image(systemName: "bag.fill")
                    .font(.title3)
                    .foregroundColor(.orange)
                    .frame(width: 36, height: 36)
                    .background(Color.orange.opacity(0.18))
                    .cornerRadius(8)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("PR")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.orange)
                            .cornerRadius(4)

                        Text(recommendation.title)
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                    Text(recommendation.subtitle)
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.75))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(12)
            .background(Color.white.opacity(0.08))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.orange.opacity(0.35), lineWidth: 1)
            )
            .cornerRadius(12)
        }
    }
}
