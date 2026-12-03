import Foundation

/// 視線計測データから好意スコア（0〜100）を算出する計算機
struct GazeScoreCalculator {
    /// 診断の基準計測時間（秒）
    static let defaultDiagnosisDuration: TimeInterval = 5.0

    /// 視線継続時間と運要素から最終スコア（0〜100）を計算する
    /// - Parameters:
    ///   - gazeDuration: 画面を注視していた累計時間（秒）
    ///   - totalDuration: 診断の総計測時間（秒）
    ///   - luckFactor: パーティー演出用のゆらぎ値（通常10〜30）
    /// - Returns: 0〜100にクランプされたスコア
    static func calculateScore(
        gazeDuration: TimeInterval,
        totalDuration: TimeInterval = defaultDiagnosisDuration,
        luckFactor: Int = Int.random(in: 10...30)
    ) -> Int {
        guard totalDuration > 0 else {
            return min(max(luckFactor, 0), 100)
        }
        let clampedGaze = min(max(gazeDuration, 0.0), totalDuration)
        let ratio = clampedGaze / totalDuration
        let baseScore = Int(ratio * 70.0)
        return min(max(baseScore + luckFactor, 0), 100)
    }
}
