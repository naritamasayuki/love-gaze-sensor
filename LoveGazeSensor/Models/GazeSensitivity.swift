import Foundation
import simd

/// ARKit 視線トラッキングの感度プリセット
enum GazeSensitivity: String, CaseIterable, Identifiable {
    case strict
    case standard
    case relaxed

    var id: String { rawValue }

    /// 画面中央を注視しているとみなす視野角の閾値（ラジアン）
    /// 距離 Z に対する横・縦のズレ角度 (atan2(|x|, |z|)) で判定するため、顔と端末の距離差に強い
    var maxAngleRadians: Float {
        switch self {
        case .strict:   return 0.14 // 約8度（厳密）
        case .standard: return 0.22 // 約12.6度（標準・眼鏡や自然な距離に適合）
        case .relaxed:  return 0.32 // 約18.3度（ゆったり・パーティー向け）
        }
    }

    /// ローカライズ済みの表示名
    var displayName: String {
        switch self {
        case .strict:   return String(localized: "sensitivity.strict")
        case .standard: return String(localized: "sensitivity.standard")
        case .relaxed:  return String(localized: "sensitivity.relaxed")
        }
    }

    /// 3D 視線ベクトル (`ARFaceAnchor.lookAtPoint`) から画面を注視しているか判定する純粋関数
    static func isLookingAtScreen(
        lookAtPoint: simd_float3,
        sensitivity: GazeSensitivity
    ) -> Bool {
        // Z が極端に小さい異常値でもゼロ除算・角度発散を防ぐため最小距離 0.15m で下限クランプ
        let depth = max(abs(lookAtPoint.z), 0.15)
        let angleX = atan2(abs(lookAtPoint.x), depth)
        let angleY = atan2(abs(lookAtPoint.y), depth)
        let limit = sensitivity.maxAngleRadians
        return angleX < limit && angleY < limit
    }
}
