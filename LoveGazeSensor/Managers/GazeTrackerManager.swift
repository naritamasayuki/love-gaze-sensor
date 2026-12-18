import SwiftUI
import ARKit
import AVFoundation
import Combine
import os

/// 視線・瞬きを追跡し、診断セッションを管理するマネージャー
final class GazeTrackerManager: NSObject, ObservableObject, ARSCNViewDelegate, ARSessionDelegate {
    @Published var isFaceDetected = false
    @Published var leftEyeBlink: Float = 0.0
    @Published var rightEyeBlink: Float = 0.0
    @Published var isLookingAtScreen = false
    @Published var gazeDuration: Double = 0.0

    // 視線診断の進行状態
    @Published var captureProgress: Double = 0.0
    @Published var isDiagnosing = false
    @Published var isFinished = false

    // デバイス・権限ステータス
    @Published var cameraAuthorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @Published var errorMessage: String?
    @Published var sensitivity: GazeSensitivity = .standard

    /// TrueDepthカメラ等によるフェイストラッキングに対応しているか
    var isFaceTrackingSupported: Bool {
        ARFaceTrackingConfiguration.isSupported
    }

    /// 瞬きシンクロ率（0〜100%）。顔が検出されていない場合は nil を返す
    var eyeOpenPercentage: Double? {
        guard isFaceDetected else { return nil }
        let clampedLeft = min(max(Double(leftEyeBlink), 0.0), 1.0)
        let clampedRight = min(max(Double(rightEyeBlink), 0.0), 1.0)
        return (1.0 - (clampedLeft + clampedRight) / 2.0) * 100.0
    }

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor", category: "GazeTracker")
    private let diagnosisDuration: TimeInterval = GazeScoreCalculator.defaultDiagnosisDuration
    private let uiUpdateInterval: TimeInterval = 0.15 // SwiftUIの再描画負荷を抑えるための更新間隔
    private let frameCheckInterval: TimeInterval = 0.2 // 顔ロスト監視のフレームチェック間隔
    private let faceLostTimeout: TimeInterval = 0.4 // トラッキング更新が途絶えた場合のタイムアウト
    private let maxNoFaceDuringScan: TimeInterval = 0.6 // 計測中に顔が外れたまま許容する最大時間

    private var lastUIUpdateTime: TimeInterval = 0
    private var lastFrameCheckTime: TimeInterval = 0
    private var lastFaceTrackedTime: TimeInterval = 0
    private var faceDetectedDuration: TimeInterval = 0
    private var consecutiveNoFaceDuration: TimeInterval = 0
    private var diagnosisTimer: Timer?
    private var lastTickTime: Date?

    deinit {
        diagnosisTimer?.invalidate()
    }

    // MARK: - カメラ権限管理

    /// 現在のカメラ権限を確認し、未決定であればリクエストする
    func checkAndRequestCameraPermission() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        DispatchQueue.main.async {
            self.cameraAuthorizationStatus = status
        }

        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.cameraAuthorizationStatus = granted ? .authorized : .denied
                    if !granted {
                        self?.logger.warning("カメラ権限がユーザーによって拒否されました")
                    }
                }
            }
        }
    }

    // MARK: - 診断制御

    /// 実際の顔が検出されている場合のみ視線診断を開始する
    func startDiagnosis() {
        diagnosisTimer?.invalidate()

        guard isFaceDetected else {
            isDiagnosing = false
            isFinished = false
            captureProgress = 0.0
            errorMessage = String(localized: "scan.error.no_face_detected")
            logger.warning("顔が検出されていないため視線診断を開始できません")
            return
        }

        lastFaceTrackedTime = CACurrentMediaTime()
        gazeDuration = 0.0
        faceDetectedDuration = 0.0
        consecutiveNoFaceDuration = 0.0
        captureProgress = 0.0
        isFinished = false
        isDiagnosing = true
        errorMessage = nil
        lastTickTime = Date()
        logger.info("ARフェイストラッキングで視線診断を開始しました")

        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.handleDiagnosisTick()
        }
        RunLoop.main.add(timer, forMode: .common)
        diagnosisTimer = timer
    }

    /// 診断状態をリセットする
    func resetDiagnosis() {
        diagnosisTimer?.invalidate()
        diagnosisTimer = nil
        isDiagnosing = false
        isFinished = false
        captureProgress = 0.0
        gazeDuration = 0.0
        faceDetectedDuration = 0.0
        consecutiveNoFaceDuration = 0.0
    }

    /// 顔が検出されていない状態へ即座にリセットする
    func clearFaceDetectionState() {
        lastFaceTrackedTime = 0
        if isFaceDetected { isFaceDetected = false }
        if isLookingAtScreen { isLookingAtScreen = false }
        if leftEyeBlink != 0.0 { leftEyeBlink = 0.0 }
        if rightEyeBlink != 0.0 { rightEyeBlink = 0.0 }
    }

    /// 最終トラッキング更新から一定時間経過していたら顔検出状態をクリアする（スタール検出防止）
    @discardableResult
    func expireStaleFaceDetectionIfNeeded(now: TimeInterval = CACurrentMediaTime()) -> Bool {
        guard isFaceDetected else { return false }
        if lastFaceTrackedTime <= 0 || (now - lastFaceTrackedTime) > faceLostTimeout {
            clearFaceDetectionState()
            return true
        }
        return false
    }

    private func isCameraTrackingNormal(_ trackingState: ARCamera.TrackingState) -> Bool {
        if case .normal = trackingState {
            return true
        }
        return false
    }

    private func abortDiagnosisDueToNoFace() {
        diagnosisTimer?.invalidate()
        diagnosisTimer = nil
        isDiagnosing = false
        isFinished = false
        captureProgress = 0.0
        gazeDuration = 0.0
        faceDetectedDuration = 0.0
        consecutiveNoFaceDuration = 0.0
        errorMessage = String(localized: "scan.error.no_face_detected")
        logger.warning("計測中に顔が検出されなくなったため視線診断を中断しました")
    }

    private func handleDiagnosisTick() {
        guard isDiagnosing, !isFinished else { return }

        _ = expireStaleFaceDetectionIfNeeded()

        let now = Date()
        let delta = now.timeIntervalSince(lastTickTime ?? now)
        lastTickTime = now

        if isFaceDetected {
            faceDetectedDuration += delta
            consecutiveNoFaceDuration = 0.0
            if isLookingAtScreen {
                gazeDuration += delta
            }
        } else {
            consecutiveNoFaceDuration += delta
            if consecutiveNoFaceDuration >= maxNoFaceDuringScan {
                abortDiagnosisDueToNoFace()
                return
            }
        }

        captureProgress = min(captureProgress + (delta / diagnosisDuration), 1.0)

        if captureProgress >= 1.0 {
            guard faceDetectedDuration >= 1.0 else {
                abortDiagnosisDueToNoFace()
                return
            }
            diagnosisTimer?.invalidate()
            diagnosisTimer = nil
            isDiagnosing = false
            isFinished = true
            logger.info("視線診断が完了しました (gazeDuration: \(self.gazeDuration, privacy: .public)s)")
        }
    }

    // MARK: - ARSessionDelegate

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let now = CACurrentMediaTime()
        guard now - lastFrameCheckTime >= frameCheckInterval else { return }
        lastFrameCheckTime = now

        let hasTrackedFace = frame.anchors
            .compactMap { $0 as? ARFaceAnchor }
            .contains { $0.isTracked && !$0.geometry.vertices.isEmpty }
        let isNormal = isCameraTrackingNormal(frame.camera.trackingState)
        let isTimedOut = lastFaceTrackedTime <= 0 || (now - lastFaceTrackedTime) > faceLostTimeout

        if !hasTrackedFace || !isNormal || isTimedOut {
            DispatchQueue.main.async {
                self.clearFaceDetectionState()
            }
        }
    }

    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        let isNormal = session.currentFrame.map { isCameraTrackingNormal($0.camera.trackingState) } ?? true
        guard isNormal,
              let faceAnchor = anchors.compactMap({ $0 as? ARFaceAnchor }).first,
              faceAnchor.isTracked,
              !faceAnchor.geometry.vertices.isEmpty else {
            DispatchQueue.main.async {
                self.clearFaceDetectionState()
            }
            return
        }

        let now = CACurrentMediaTime()
        lastFaceTrackedTime = now

        guard now - lastUIUpdateTime >= uiUpdateInterval else { return }
        lastUIUpdateTime = now

        let blendShapes = faceAnchor.blendShapes
        let leftBlink = blendShapes[.eyeBlinkLeft]?.floatValue ?? 0.0
        let rightBlink = blendShapes[.eyeBlinkRight]?.floatValue ?? 0.0
        let lookAtPoint = faceAnchor.lookAtPoint
        let currentSensitivity = self.sensitivity
        let looking = GazeSensitivity.isLookingAtScreen(
            lookAtPoint: lookAtPoint,
            sensitivity: currentSensitivity
        )

        DispatchQueue.main.async {
            if !self.isFaceDetected {
                self.isFaceDetected = true
            }
            if abs(self.leftEyeBlink - leftBlink) > 0.03 {
                self.leftEyeBlink = leftBlink
            }
            if abs(self.rightEyeBlink - rightBlink) > 0.03 {
                self.rightEyeBlink = rightBlink
            }
            if self.isLookingAtScreen != looking {
                self.isLookingAtScreen = looking
            }
        }
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        if anchors.contains(where: { $0 is ARFaceAnchor }) {
            DispatchQueue.main.async {
                self.clearFaceDetectionState()
            }
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        logger.warning("ARSessionが中断されました")
        DispatchQueue.main.async {
            self.clearFaceDetectionState()
            if self.isDiagnosing {
                self.abortDiagnosisDueToNoFace()
            }
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        logger.error("ARSessionエラー: \(error.localizedDescription, privacy: .public)")
        DispatchQueue.main.async {
            self.errorMessage = error.localizedDescription
            self.clearFaceDetectionState()
            self.resetDiagnosis()
        }
    }
}
