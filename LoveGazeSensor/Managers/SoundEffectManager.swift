import Foundation
import AVFoundation
import os

/// スキャン演出用の効果音種別
enum SoundEffect: CaseIterable {
    case scanStart
    case scanTick
    case scanComplete
}

/// AVAudioEngine を用いてサイバー風の効果音（SE）をオンデバイス合成・再生するマネージャー
final class SoundEffectManager {
    static let shared = SoundEffectManager()

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let sampleRate: Double = 44_100.0
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor",
        category: "SoundEffectManager"
    )
    private var isEngineConfigured = false

    init() {
        configureAudioEngine()
    }

    /// 効果音を再生する（ミュート設定時やサイレントモード時は静かにスキップ）
    func play(_ effect: SoundEffect, isEnabled: Bool = true) {
        guard isEnabled else { return }

        guard let buffer = makePCMBuffer(for: effect) else {
            logger.warning("効果音バッファの生成に失敗しました")
            return
        }

        ensureEngineRunning()
        guard engine.isRunning else { return }

        playerNode.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }

    /// 効果音ごとの PCM オーディオバッファを合成する（ユニットテスト可能）
    func makePCMBuffer(for effect: SoundEffect) -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return nil
        }

        let samples: [Float]
        switch effect {
        case .scanStart:
            // 上昇サイバースイープ（440Hz -> 880Hz, 0.18秒）
            samples = synthesizeSweep(startFreq: 440, endFreq: 880, duration: 0.18, volume: 0.25)
        case .scanTick:
            // スキャン中の軽快な電子パルス（1046Hz, 0.06秒）
            samples = synthesizeTone(frequency: 1046.5, duration: 0.06, volume: 0.14)
        case .scanComplete:
            // 結果発表チャイム（C5 -> E5 -> G5 -> C6）
            samples = synthesizeTone(frequency: 523.25, duration: 0.09, volume: 0.22)
                + synthesizeTone(frequency: 659.25, duration: 0.09, volume: 0.22)
                + synthesizeTone(frequency: 783.99, duration: 0.09, volume: 0.24)
                + synthesizeTone(frequency: 1046.5, duration: 0.22, volume: 0.28)
        }

        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(samples.count)
        ) else {
            return nil
        }

        buffer.frameLength = AVAudioFrameCount(samples.count)
        if let channelData = buffer.floatChannelData?[0] {
            for i in 0..<samples.count {
                channelData[i] = samples[i]
            }
        }
        return buffer
    }

    // MARK: - 内部音声合成

    private func configureAudioEngine() {
        do {
            // サイレントスイッチに従い、他アプリの音楽再生を止めない ambient カテゴリを使用
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        } catch {
            logger.error("AVAudioSession設定エラー: \(error.localizedDescription, privacy: .public)")
        }

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return
        }
        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: format)
        isEngineConfigured = true
    }

    private func ensureEngineRunning() {
        guard isEngineConfigured, !engine.isRunning else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
        } catch {
            logger.error("AVAudioEngine起動エラー: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func synthesizeTone(frequency: Double, duration: Double, volume: Float) -> [Float] {
        let frameCount = Int(sampleRate * duration)
        guard frameCount > 0 else { return [] }
        var result = [Float](repeating: 0, count: frameCount)
        let twoPi = 2.0 * Double.pi
        let fadeFrames = min(frameCount / 5, Int(sampleRate * 0.015))

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            var env: Float = 1.0
            if i < fadeFrames {
                env = Float(i) / Float(max(fadeFrames, 1))
            } else if i > frameCount - fadeFrames {
                env = Float(frameCount - i) / Float(max(fadeFrames, 1))
            }
            result[i] = Float(sin(twoPi * frequency * t)) * volume * env
        }
        return result
    }

    private func synthesizeSweep(startFreq: Double, endFreq: Double, duration: Double, volume: Float) -> [Float] {
        let frameCount = Int(sampleRate * duration)
        guard frameCount > 0 else { return [] }
        var result = [Float](repeating: 0, count: frameCount)
        let twoPi = 2.0 * Double.pi
        var phase = 0.0
        let fadeFrames = min(frameCount / 5, Int(sampleRate * 0.015))

        for i in 0..<frameCount {
            let progress = Double(i) / Double(frameCount)
            let freq = startFreq + (endFreq - startFreq) * progress
            phase += twoPi * freq / sampleRate
            var env: Float = 1.0
            if i < fadeFrames {
                env = Float(i) / Float(max(fadeFrames, 1))
            } else if i > frameCount - fadeFrames {
                env = Float(frameCount - i) / Float(max(fadeFrames, 1))
            }
            result[i] = Float(sin(phase)) * volume * env
        }
        return result
    }
}
