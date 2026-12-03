import SwiftUI

/// 視線診断の結果詳細とSNSシェアを提供するモーダルビュー
struct ResultDetailView: View {
    let score: Int
    let profile: ResultProfile
    var analyzedImage: UIImage? = nil
    var onRetry: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [Color(hex: "0D010D"), Color(hex: "1F0221")]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                Text("result.header")
                    .font(.headline)
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.top, 30)

                if let analyzedImage {
                    Image(uiImage: analyzedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 84, height: 84)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(profile.badgeColor, lineWidth: 2))
                        .shadow(color: profile.badgeColor.opacity(0.4), radius: 8)
                }

                // 点数表示
                VStack(spacing: 4) {
                    Text("\(score)%")
                        .font(.system(size: 80, weight: .black, design: .rounded))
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
                        .font(.system(size: 22, weight: .bold))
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

                // 診断結果の説明文とアドバイス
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
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(15)
                    .padding(.horizontal)
                }

                // シェア・リトライボタン
                VStack(spacing: 12) {
                    ShareLink(item: profile.makeShareText(score: score)) {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("result.share_button")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.pink)
                        .cornerRadius(12)
                    }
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
                .padding(.bottom, 20)
            }
        }
    }
}
