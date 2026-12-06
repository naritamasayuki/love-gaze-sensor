import XCTest
@testable import LoveGazeSensor

final class SoundEffectManagerTests: XCTestCase {
    func testAllSoundEffectsSynthesizeValidPCMBuffer() {
        let manager = SoundEffectManager()
        for effect in SoundEffect.allCases {
            let buffer = manager.makePCMBuffer(for: effect)
            XCTAssertNotNil(buffer, "効果音 \(effect) のバッファ生成に失敗しました")
            XCTAssertGreaterThan(buffer?.frameLength ?? 0, 0)
        }
    }

    func testPlayWhenDisabledDoesNotCrash() {
        let manager = SoundEffectManager()
        manager.play(.scanStart, isEnabled: false)
        manager.play(.scanTick, isEnabled: false)
        manager.play(.scanComplete, isEnabled: false)
    }
}
