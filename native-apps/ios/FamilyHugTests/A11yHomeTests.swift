import XCTest
@testable import FamilyHug

/// Spoken text of the check-in and Help buttons, in both languages (the app language is read from UserDefaults by tr()).
@MainActor
final class A11yHomeTests: XCTestCase {
    private let key = "fh.lang"
    private var saved: String?
    override func setUp() { saved = UserDefaults.standard.string(forKey: key) }
    override func tearDown() { UserDefaults.standard.set(saved, forKey: key) }
    private func lang(_ c: String) { UserDefaults.standard.set(c, forKey: key) }

    func testHeroSpeaksLabelStateAndHintInVietnamese() {
        lang("vi")
        XCTAssertEqual(CheckInA11y.label("Tôi vẫn khỏe"), "Tôi vẫn khỏe")
        XCTAssertEqual(CheckInA11y.value(.pending), "")
        XCTAssertEqual(CheckInA11y.hint(.pending), "Chạm hai lần để báo cho gia đình")
        XCTAssertEqual(CheckInA11y.value(.failed), "Chưa gửi được")
        XCTAssertEqual(CheckInA11y.value(.queued), "Chưa gửi được, sẽ gửi lại khi có mạng")
    }

    func testHeroSpeaksEnglish() {
        lang("en")
        XCTAssertEqual(CheckInA11y.label("Tôi vẫn khỏe"), "Tôi vẫn khỏe", "the action label is server/demo content")
        XCTAssertEqual(CheckInA11y.hint(.pending), "Double-tap to tell your family you are well")
        XCTAssertEqual(CheckInA11y.value(.confirmed(Date())), "Reported")
        XCTAssertEqual(CheckInA11y.value(.notDue("08:00")), "Not time yet, opens at 08:00")
    }

    func testResultsAreAnnouncedButWaitingStatesAreNot() {
        for s in [HeroState.confirmed(Date()), .queued, .failed, .expired] { XCTAssertNotNil(CheckInA11y.announcement(s), "\(s)") }
        for s in [HeroState.pending, .submitting, .alreadyConfirmed(Date())] { XCTAssertNil(CheckInA11y.announcement(s), "\(s)") }
    }

    func testHelpValueHintAndAnnouncements() {
        lang("en")
        XCTAssertEqual(HomeA11y.helpValue(.sending, status: nil), "Sending")
        XCTAssertEqual(HomeA11y.helpValue(.sent(Date()), status: nil), "Family notified")
        XCTAssertEqual(HomeA11y.helpHint(.idle), "Double-tap to tell your family you need help")
        XCTAssertNil(HomeA11y.helpAnnouncement(.idle))
        XCTAssertNotNil(HomeA11y.helpAnnouncement(.sending))
        XCTAssertNotNil(HomeA11y.helpAnnouncement(.sent(Date())))
        XCTAssertNotNil(HomeA11y.helpAnnouncement(.failed))
    }

    func testEveryAnnouncementHasEnglish() {
        lang("en")
        let all = [HeroState.confirmed(Date()), .queued, .failed, .expired, .notDue(nil)].compactMap(CheckInA11y.announcement)
            + [HelpModel.State.sending, .sent(Date()), .failed].compactMap(HomeA11y.helpAnnouncement)
        for k in all { XCTAssertNil(try! NSRegularExpression(pattern: "[ăâđêôơưàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ]", options: .caseInsensitive).firstMatch(in: k, range: NSRange(k.startIndex..., in: k)), "Vietnamese left in English: \(k)") }
    }
}
