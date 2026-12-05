import XCTest
@testable import LoveGazeSensor

final class DiagnosisHistoryStoreTests: XCTestCase {
    private var testDefaults: UserDefaults!
    private let suiteName = "com.antigravity.lovegazesensor.tests.history"

    override func setUp() {
        super.setUp()
        testDefaults = UserDefaults(suiteName: suiteName)
        testDefaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        testDefaults.removePersistentDomain(forName: suiteName)
        testDefaults = nil
        super.tearDown()
    }

    func testFreePlanCapsAtFiveRecords() {
        let store = DiagnosisHistoryStore(userDefaults: testDefaults, storageKey: "test_history")
        for i in 1...8 {
            store.add(score: i * 10, profile: .determine(from: i * 10), mode: .liveAR, isPremium: false)
        }
        XCTAssertEqual(store.records.count, DiagnosisHistoryStore.freeLimit)
        XCTAssertEqual(store.records.first?.score, 80)
    }

    func testPremiumPlanAllowsMoreThanFiveRecordsAndPersists() {
        let store = DiagnosisHistoryStore(userDefaults: testDefaults, storageKey: "test_history_pro")
        for i in 1...10 {
            store.add(score: i * 9, profile: .determine(from: i * 9), mode: .photo, isPremium: true)
        }
        XCTAssertEqual(store.records.count, 10)

        let reloaded = DiagnosisHistoryStore(userDefaults: testDefaults, storageKey: "test_history_pro")
        XCTAssertEqual(reloaded.records.count, 10)
        XCTAssertEqual(reloaded.records.first?.mode, .photo)
    }

    func testClearAllRemovesRecords() {
        let store = DiagnosisHistoryStore(userDefaults: testDefaults, storageKey: "test_history_clear")
        store.add(score: 75, profile: .sweetLockOn, mode: .demo, isPremium: false)
        XCTAssertEqual(store.records.count, 1)

        store.clearAll()
        XCTAssertTrue(store.records.isEmpty)
    }
}
