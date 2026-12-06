import XCTest
@testable import FamilyHug

/// Spoken text and translated messages of the Family, Members, Schedules, Setup and Auth features, in both languages.
/// The app language is read by `tr()` from UserDefaults, so each test sets it first and restores it after.
@MainActor
final class A11yFamilyTests: XCTestCase {
    private let key = "fh.lang"
    private var saved: String?
    override func setUp() { saved = UserDefaults.standard.string(forKey: key) }
    override func tearDown() { UserDefaults.standard.set(saved, forKey: key) }
    private func lang(_ c: String) { UserDefaults.standard.set(c, forKey: key) }

    private let late = DashMember(id: "kid", name: "Bé Bin", question: "Con đã đến trường chưa?", timeLabel: "07:30",
                                  status: .overdue, phone: "0900000000", overdueMinutes: 130)
    /// "No check-in routine" is the app's own text (a key), unlike the demo questions which are content.
    private var none: DashMember { DashMember(id: "x", name: "An", question: tr("no_check_in_routine"), timeLabel: "--:--",
                                              status: .pending, phone: "") }

    private static let vi = try! NSRegularExpression(pattern: "[ăâđêôơưàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ]", options: .caseInsensitive)
    private func assertEnglish(_ s: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(Self.vi.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), "Vietnamese left in English text: \(s)", file: file, line: line)
    }

    func testDashboardSummaryIsOneSentenceInBothLanguages() {
        lang("vi")
        XCTAssertEqual(FamilyA11y.summary(done: 2, waiting: 1, overdue: 2, total: 5), "2 trên 5 hoàn thành, 1 chờ, 2 quá hạn")
        lang("en")
        XCTAssertEqual(FamilyA11y.summary(done: 2, waiting: 1, overdue: 2, total: 5), "2 of 5 done, 1 waiting, 2 overdue")
    }

    func testOverdueRowSpeaksNameQuestionLevelAndHowLong() {
        lang("vi")
        XCTAssertEqual(FamilyA11y.overdueRow(late), "Bé Bin, Con đã đến trường chưa?, mức Nặng, quá hạn 2 giờ 10")
        lang("en")
        let s = FamilyA11y.overdueRow(late)
        XCTAssertTrue(s.contains("Bé Bin") && s.contains("level Heavy") && s.contains("overdue 2 h 10"), s)
        XCTAssertTrue(s.contains("Con đã đến trường chưa?"), "demo question content is not translated: \(s)")
    }

    func testMemberRowSkipsPlaceholderTimeAndStatusIsAWord() {
        lang("en")
        XCTAssertEqual(FamilyA11y.memberLabel(late).hasSuffix("at 07:30"), true)
        XCTAssertFalse(FamilyA11y.memberLabel(none).contains("--"))
        XCTAssertEqual(FamilyA11y.status(late), "Overdue")
        XCTAssertEqual(FamilyA11y.status(none), "Waiting to confirm")
        assertEnglish(FamilyA11y.memberLabel(none))
    }

    func testOverdueDurationBoundaries() {
        lang("vi")
        XCTAssertEqual(overdueLabel(45), "45 phút"); XCTAssertEqual(overdueLabel(60), "1 giờ"); XCTAssertEqual(overdueLabel(130), "2 giờ 10")
        lang("en")
        XCTAssertEqual(overdueLabel(45), "45 min"); XCTAssertEqual(overdueLabel(60), "1 h"); XCTAssertEqual(overdueLabel(125), "2 h 05")
        XCTAssertEqual(OverdueLevel(minutes: 61).text, "Heavy"); XCTAssertEqual(OverdueLevel(minutes: 30).text, "Medium"); XCTAssertEqual(OverdueLevel(minutes: 5).text, "Light")
    }

    func testCodesAndPhonesAreReadCharacterByCharacter() {
        lang("vi")
        XCTAssertEqual(spokenCode("123456"), "Mã 1 2 3 4 5 6")
        lang("en")
        XCTAssertEqual(spokenCode("AB23"), "Code A B 2 3")
        XCTAssertEqual(spokenPhone("0901234567"), "0 9 0 1 2 3 4 5 6 7")
    }

    func testValidationMessagesFollowTheLanguage() {
        lang("vi")
        XCTAssertEqual(MemberRules.name("a"), "Nhập tên (ít nhất 2 ký tự)")
        lang("en")
        for m in [MemberRules.name("a"), MemberRules.phone("123"), MemberRules.lastAdmin, MemberRules.removeSelf, MemberRules.addFailed,
                  ScheduleRules.members([]), ScheduleRules.weekdays([]), ScheduleRules.question(.custom, ""),
                  AuthRules.name("a"), AuthRules.identifier("x"), AuthRules.password("1"),
                  SetupRules.familyName("a"), SetupRules.personName("a"), MemberFailure.invalid.text, MemberFailure.server.text] {
            XCTAssertNotNil(m); assertEnglish(m!)
        }
        XCTAssertEqual(AuthRules.password("1"), "Password needs at least 8 characters")
    }

    func testServerErrorTextFollowsTheLanguage() {
        lang("en")
        XCTAssertEqual(APIText.message(APIError(status: 409, code: "IDENTIFIER_TAKEN")), "This account already exists. Please sign in.")
        assertEnglish(APIText.message(NetworkError()))
        XCTAssertTrue(APIText.message(APIError(status: 500, code: "BOOM")).contains("BOOM"))
        lang("vi")
        XCTAssertEqual(APIText.message(APIError(status: 409, code: "IDENTIFIER_TAKEN")), "Tài khoản này đã tồn tại. Hãy đăng nhập.")
    }

    func testScheduleTextsAreTranslatedAndWeekdaysAreSpokenInFull() {
        lang("en")
        XCTAssertEqual(CheckKind.medicine.question, "Did you take your medicine?")
        XCTAssertEqual(ScheduleRules.days(ScheduleRules.everyDay), "Every day")
        XCTAssertEqual(ScheduleRules.days([1, 7]), "Mon, Sun")
        XCTAssertEqual(ScheduleRules.dayFull(1), "Monday"); XCTAssertEqual(ScheduleRules.dayFull(7), "Sunday")
        XCTAssertEqual(ReminderRules.repeatText(0), "Remind once only"); XCTAssertEqual(ReminderRules.repeatText(10), "Every 10 min")
        for k in CheckKind.allCases { assertEnglish(k.title); assertEnglish(k.action); assertEnglish(k.question) }
        for d in 1...7 { assertEnglish(ScheduleRules.dayFull(d)) }
        let s = Schedule(id: "a", familyId: "f", memberIds: [], kind: .health, minutes: 480, weekdays: ScheduleRules.everyDay, active: false)
        XCTAssertEqual(s.pauseLabel(Date()), "Paused until resumed")
        lang("vi")
        XCTAssertEqual(ScheduleRules.dayFull(1), "Thứ Hai"); XCTAssertEqual(s.pauseLabel(Date()), "Tạm dừng đến khi bật lại")
    }

    func testStoreMessagesAreSpokenInTheChosenLanguage() {
        lang("en")
        let store = SchedulesStore(items: SchedulesStore.demo)
        _ = store.remove("s1")
        XCTAssertEqual(store.notice?.text, "Routine deleted")
        var d = ScheduleDraft(); d.memberIds = ["ba"]
        _ = store.save(d, familyId: "nguyen")
        XCTAssertEqual(store.notice?.text, "Routine created")
        let m = MembersStore(roster: Demo.roster)
        m.flash(tr("value_added", "An"))
        XCTAssertEqual(m.notice, "An added")
    }

    func testDemoQuestionsAreContentNotUI() {
        lang("en")
        for q in ["Hôm nay có khỏe không?", "Con đã đến trường chưa?", "Bạn đã uống thuốc chưa?", "Bạn đã về nhà chưa?"] {
            XCTAssertEqual(L(q), q, "demo/server text passes through unchanged")
        }
        assertEnglish(tr("no_check_in_routine"))
    }
}
