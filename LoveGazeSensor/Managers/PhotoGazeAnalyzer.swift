import UIKit
import Vision
import os

/// 写真解析時のエラー種別
enum PhotoGazeError: LocalizedError, Equatable {
    case invalidImage
    case noFaceDetected
    case analysisFailed

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return String(localized: "photo.error.load_failed")
        case .noFaceDetected:
            return String(localized: "photo.error.no_face")
        case .analysisFailed:
            return String(localized: "photo.error.analysis_failed")
        }
    }
}

/// 写真からの視線解析結果
struct PhotoGazeAnalysisResult: Equatable {
    let faceCount: Int
    let eyeContactRatio: Double // 0.0 〜 1.0
    let score: Int              // 0 〜 100
}

/// 静止画（写真）から Vision フレームワークを用いて視線・カメラ目線度を解析するアナライザー
struct PhotoGazeAnalyzer {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor",
        category: "PhotoGazeAnalyzer"
    )

    /// 静止画を非同期で解析し、視線スコアを返す
    static func analyze(image: UIImage) async throws -> PhotoGazeAnalysisResult {
        guard let cgImage = image.cgImage else {
            throw PhotoGazeError.invalidImage
        }

        let orientation = cgImagePropertyOrientation(from: image.imageOrientation)

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNDetectFaceLandmarksRequest()
                #if targetEnvironment(simulator)
                request.usesCPUOnly = true
                #endif

                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    logger.error("VNImageRequestHandler実行失敗: \(error.localizedDescription, privacy: .public)")
                    continuation.resume(throwing: PhotoGazeError.analysisFailed)
                    return
                }

                guard let observations = request.results, !observations.isEmpty else {
                    logger.info("写真から顔が検出されませんでした")
                    continuation.resume(throwing: PhotoGazeError.noFaceDetected)
                    return
                }

                // 信頼度が十分でランドマークが検出された顔のみを対象にする（物体等への誤検出防止）
                let validFaces = observations.filter { $0.confidence >= 0.5 && $0.landmarks != nil }
                guard let primaryFace = validFaces.max(by: {
                    ($0.boundingBox.width * $0.boundingBox.height) < ($1.boundingBox.width * $1.boundingBox.height)
                }) else {
                    logger.info("信頼できる顔ランドマークが検出されませんでした")
                    continuation.resume(throwing: PhotoGazeError.noFaceDetected)
                    return
                }

                let ratio = calculateEyeContactRatio(from: primaryFace)
                let simulatedGazeDuration = ratio * GazeScoreCalculator.defaultDiagnosisDuration
                let score = GazeScoreCalculator.calculateScore(gazeDuration: simulatedGazeDuration)

                let result = PhotoGazeAnalysisResult(
                    faceCount: observations.count,
                    eyeContactRatio: ratio,
                    score: score
                )
                logger.info("写真解析完了: faces=\(observations.count), ratio=\(ratio, privacy: .public), score=\(score)")
                continuation.resume(returning: result)
            }
        }
    }

    /// 顔観測データ（顔の向きと瞳孔位置）からカメラ目線度（0.0〜1.0）を算出する
    static func calculateEyeContactRatio(from face: VNFaceObservation) -> Double {
        let yawRadians = face.yaw?.doubleValue ?? 0.0
        let pitchRadians = face.pitch?.doubleValue ?? 0.0

        let pupilCenterScore = calculatePupilCenterScore(landmarks: face.landmarks)
        return calculateEyeContactRatio(
            yawRadians: yawRadians,
            pitchRadians: pitchRadians,
            pupilCenterScore: pupilCenterScore
        )
    }

    /// 顔の角度（ラジアン）と瞳孔中央スコアからカメラ目線度（0.0〜1.0）を算出する純粋関数
    static func calculateEyeContactRatio(
        yawRadians: Double,
        pitchRadians: Double,
        pupilCenterScore: Double?
    ) -> Double {
        // 正面（0 rad）に近いほど1.0、約45度（0.785 rad）以上で0.0に近づく
        let maxAngle = Double.pi / 4.0
        let yawScore = max(0.0, 1.0 - abs(yawRadians) / maxAngle)
        let pitchScore = max(0.0, 1.0 - abs(pitchRadians) / maxAngle)
        let headPoseScore = (yawScore * 0.65) + (pitchScore * 0.35)

        if let pupilScore = pupilCenterScore {
            // 瞳孔の中央度と顔の正面度をバランス良く組み合わせる
            return min(max((pupilScore * 0.55) + (headPoseScore * 0.45), 0.0), 1.0)
        }
        return min(max(headPoseScore, 0.0), 1.0)
    }

    /// 左右の目のランドマークから瞳孔が目の中心にどれだけ近いか（0.0〜1.0）を算出する
    private static func calculatePupilCenterScore(landmarks: VNFaceLandmarks2D?) -> Double? {
        guard let landmarks else { return nil }

        var eyeScores: [Double] = []
        if let leftEye = landmarks.leftEye, let leftPupil = landmarks.leftPupil {
            if let score = singleEyeCenterScore(eyeRegion: leftEye, pupilRegion: leftPupil) {
                eyeScores.append(score)
            }
        }
        if let rightEye = landmarks.rightEye, let rightPupil = landmarks.rightPupil {
            if let score = singleEyeCenterScore(eyeRegion: rightEye, pupilRegion: rightPupil) {
                eyeScores.append(score)
            }
        }

        guard !eyeScores.isEmpty else { return nil }
        return eyeScores.reduce(0.0, +) / Double(eyeScores.count)
    }

    /// 片目の輪郭バウンディングボックスに対する瞳孔の水平中央度を算出する
    private static func singleEyeCenterScore(
        eyeRegion: VNFaceLandmarkRegion2D,
        pupilRegion: VNFaceLandmarkRegion2D
    ) -> Double? {
        let eyePoints = eyeRegion.normalizedPoints
        let pupilPoints = pupilRegion.normalizedPoints
        guard !eyePoints.isEmpty, !pupilPoints.isEmpty else { return nil }

        let xs = eyePoints.map { Double($0.x) }
        guard let minX = xs.min(), let maxX = xs.max(), maxX > minX else { return nil }

        let eyeCenterX = (minX + maxX) / 2.0
        let eyeHalfWidth = (maxX - minX) / 2.0
        let pupilCenterX = pupilPoints.map { Double($0.x) }.reduce(0.0, +) / Double(pupilPoints.count)

        let normalizedOffset = abs(pupilCenterX - eyeCenterX) / eyeHalfWidth
        return max(0.0, 1.0 - min(normalizedOffset, 1.0))
    }

    /// UIImage.Orientation を CGImagePropertyOrientation に変換する
    static func cgImagePropertyOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
