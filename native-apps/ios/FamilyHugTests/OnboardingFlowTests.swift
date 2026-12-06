import XCTest
@testable import FamilyHug

private struct MemoryStore: OnboardingStore { var seen = false }

final class OnboardingFlowTests: XCTestCase {
    func testNewUserGoesToStepOne() {
        XCTAssertEqual(EntryFlow.afterSplash(store: MemoryStore()), .intro(1))
    }

    func testSeenUserGoesToWelcome() {
        XCTAssertEqual(EntryFlow.afterSplash(store: MemoryStore(seen: true)), .welcome)
    }

    func testContinueWalksThroughSteps() {
        var s: OnboardingStore = MemoryStore()
        XCTAssertEqual(EntryFlow.next(from: 1, store: &s), .intro(2))
        XCTAssertEqual(EntryFlow.next(from: 2, store: &s), .intro(3))
        XCTAssertFalse(s.seen, "not saved until the end")
    }

    func testStartOnLastStepSavesAndOpensWelcome() {
        var s: OnboardingStore = MemoryStore()
        XCTAssertEqual(EntryFlow.next(from: 3, store: &s), .welcome)
        XCTAssertTrue(s.seen)
    }

    func testSkipFromAnyStepSaves() {
        for _ in 1...3 {
            var s: OnboardingStore = MemoryStore()
            XCTAssertEqual(EntryFlow.skip(store: &s), .welcome)
            XCTAssertTrue(s.seen)
        }
    }

    func testUserDefaultsStorePersists() {
        let d = UserDefaults(suiteName: "fh.test.\(UUID())")!
        var a: OnboardingStore = UserDefaultsOnboardingStore(defaults: d)
        XCTAssertFalse(a.seen)
        a.seen = true
        XCTAssertTrue(UserDefaultsOnboardingStore(defaults: d).seen)
    }

    func testSosCopyDoesNotClaimEmergencyServices() {
        let t = OnboardingStep.all[2].text
        XCTAssertTrue(t.contains("người thân"))
        XCTAssertTrue(t.contains("không phải cuộc gọi cấp cứu"))
    }

    func testEveryStepImageIsInTheBundle() {
        for s in OnboardingStep.all { XCTAssertNotNil(UIImage(named: s.image), s.image) }
        XCTAssertNotNil(UIImage(named: "Logo"))
    }
}
