import SwiftUI

/// SNS シェアカード上の顔写真プライバシー保護モード
enum SharePrivacyMaskMode: String, CaseIterable, Identifiable, Sendable {
    case sticker
    case blur
    case none

    var id: String { rawValue }

    var localizedTitleKey: String {
        switch self {
        case .sticker: return "share.privacy_mask.sticker"
        case .blur: return "share.privacy_mask.blur"
        case .none: return "share.privacy_mask.none"
        }
    }
}

/// SNS シェア用に画像化されるサイバー風診断結果カードビュー（4:5 比率）
struct ShareResultCardView: View {
    let score: Int
    let profile: ResultProfile
    let analyzedImage: UIImage?
    var privacyMaskMode: SharePrivacyMaskMode = .sticker

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [Color(hex: "09091A"), Color(hex: "1C0626"), Color(hex: "0D102C")]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // サイバー風の装飾リング
            Circle()
                .stroke(profile.badgeColor.opacity(0.22), lineWidth: 2)
                .frame(width: 420, height: 420)
                .offset(y: -40)

            Circle()
                .stroke(Color.cyan.opacity(0.16), style: StrokeStyle(lineWidth: 2, dash: [8, 8]))
                .frame(width: 470, height: 470)
                .offset(y: -40)

            VStack(spacing: 22) {
                // ヘッダー
                VStack(spacing: 4) {
                    Text("app.title")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.pink)
                    Text("app.subtitle")
                        .font(.caption)
                        .foregroundColor(.cyan.opacity(0.8))
                        .tracking(3)
                }
                .padding(.top, 28)

                if let analyzedImage {
                    ZStack {
                        Image(uiImage: analyzedImage)
                            .resizable()
                            .scaledToFill()
                            .blur(radius: privacyMaskMode == .blur ? 14 : 0)

                        if privacyMaskMode == .sticker {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: "2B0A3D"), Color(hex: "6E135F")],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                            Image(systemName: "heart.circle.fill")
                                .font(.system(size: 56))
                                .foregroundStyle(.pink, .white.opacity(0.9))
                                .shadow(color: .pink.opacity(0.7), radius: 8)
                        }
                    }
                    .frame(width: 110, height: 110)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(profile.badgeColor, lineWidth: 3))
                    .shadow(color: profile.badgeColor.opacity(0.6), radius: 10)
                }

                // スコア
                VStack(spacing: 6) {
                    Text("\(score)%")
                        .font(.system(size: 96, weight: .black, design: .rounded))
                        .foregroundColor(profile.badgeColor)
                        .shadow(color: profile.badgeColor.opacity(0.6), radius: 18)

                    Text("result.score_label")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.75))
                }

                // 称号バッジ
                VStack(spacing: 8) {
                    Text("result.title_label")
                        .font(.caption)
                        .foregroundColor(.gray)

                    Text(profile.title)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(profile.badgeColor.opacity(0.28))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(profile.badgeColor, lineWidth: 2)
                        )
                        .cornerRadius(12)
                }
                .padding(.horizontal, 24)

                // アドバイス抜粋
                Text(profile.advice)
                    .font(.subheadline)
                    .foregroundColor(.cyan)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.06))
                    .cornerRadius(14)
                    .padding(.horizontal, 24)

                Spacer()

                // フッター（ハッシュタグ + App Store 導線・QRコード）
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("share.card.appstore_cta")
                            .font(.caption.bold())
                            .foregroundColor(.white)

                        Text(profile.shareHashtags)
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(2)
                    }

                    Spacer()

                    if let qrImage = AppStoreQRCodeGenerator.generate(size: 132) {
                        VStack(spacing: 3) {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .frame(width: 58, height: 58)
                                .padding(4)
                                .background(Color.white)
                                .cornerRadius(8)

                            Text("App Store")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.cyan)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 22)
            }
        }
        .frame(width: 540, height: 675)
    }
}
