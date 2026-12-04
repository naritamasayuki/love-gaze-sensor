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

    // 視線診断ゲームの進行状態
    @Published var captureProgress: Double = 0.0
    @Published var isDiagnosing = false
    @Published var isFinished = false

    // デバイス・権限ステータス
    @Published var cameraAuthorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @Published var isDemoMode = false
    @Published var errorMessage: String?

    /// TrueDepthカメラ等によるフェイストラッキングに対応しているか
    var isFaceTrackingSupported: Bool {
        ARFaceTrackingConfiguration.isSupported
    }

    /// 瞬きシンクロ率（0〜100%）の算出
    var eyeOpenPercentage: Double {
        let clampedLeft = min(max(Double(leftEyeBlink), 0.0), 1.0)
        let clampedRight = min(max(Double(rightEyeBlink), 0.0), 1.0)
        return (1.0 - (clampedLeft + clampedRight) / 2.0) * 100.0
    }

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor", category: "GazeTracker")
    private let gazeThreshold: Float = 0.15 // 視線が中央付近にあるかの閾値（実機距離を考慮）
    private let diagnosisDuration: TimeInterval = GazeScoreCalculator.defaultDiagnosisDuration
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

    /// 視線診断を開始する（非対応端末・シミュレータ時はデモモードで実行可能）
    func startDiagnosis(demo: Bool = false) {
        diagnosisTimer?.invalidate()

        isDemoMode = demo
        gazeDuration = 0.0
        captureProgress = 0.0
        isFinished = false
        isDiagnosing = true
        errorMessage = nil
        lastTickTime = Date()

        if demo {
            isFaceDetected = true
            isLookingAtScreen = true
            leftEyeBlink = 0.05
            rightEyeBlink = 0.05
            logger.info("デモモードで視線診断を開始しました")
        } else {
            logger.info("ARフェイストラッキングで視線診断を開始しました")
        }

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
        if isDemoMode {
            isDemoMode = false
            isFaceDetected = false
            isLookingAtScreen = false
        }
    }

    private func handleDiagnosisTick() {
        guard isDiagnosing, !isFinished else { return }

        let now = Date()
        let delta = now.timeIntervalSince(lastTickTime ?? now)
        lastTickTime = now

        if isDemoMode {
            // デモモード時は自然なゆらぎをシミュレート
            let flicker = Float.random(in: 0.0...0.2)
            leftEyeBlink = flicker
            rightEyeBlink = flicker
            isLookingAtScreen = Double.random(in: 0.0...1.0) > 0.15
        }

        if isFaceDetected && isLookingAtScreen {
            gazeDuration += delta
        }

        captureProgress = min(captureProgress + (delta / diagnosisDuration), 1.0)

        if captureProgress >= 1.0 {
            diagnosisTimer?.invalidate()
            diagnosisTimer = nil
            isDiagnosing = false
            isFinished = true
            logger.info("視線診断が完了しました (gazeDuration: \(self.gazeDuration, privacy: .public)s)")
        }
    }

    // MARK: - ARSCNViewDelegate

    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        guard !isDemoMode else { return }

        guard let faceAnchor = anchors.compactMap({ $0 as? ARFaceAnchor }).first else {
            DispatchQueue.main.async {
                self.isFaceDetected = false
                self.isLookingAtScreen = false
            }
            return
        }

        DispatchQueue.main.async {
            self.isFaceDetected = faceAnchor.isTracked

            // 1. 瞬きの検知（0.0が全開、1.0が全閉）
            let blendShapes = faceAnchor.blendShapes
            if let leftBlink = blendShapes[.eyeBlinkLeft]?.floatValue,
               let rightBlink = blendShapes[.eyeBlinkRight]?.floatValue {
                self.leftEyeBlink = leftBlink
                self.rightEyeBlink = rightBlink
            }

            // 2. 簡易視線トラッキング（lookAtPointがカメラ中央付近にあるか）
            let lookAtPoint = faceAnchor.lookAtPoint
            let gazeX = abs(lookAtPoint.x)
            let gazeY = abs(lookAtPoint.y)
            self.isLookingAtScreen = faceAnchor.isTracked && (gazeX < self.gazeThreshold && gazeY < self.gazeThreshold)
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        logger.error("ARSessionエラー: \(error.localizedDescription, privacy: .public)")
        DispatchQueue.main.async {
            self.errorMessage = error.localizedDescription
            self.isFaceDetected = false
            self.isLookingAtScreen = false
        }
    }
}
