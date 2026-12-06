import XCTest
@testable import FamilyHug

/// Spoken text and date/number formats of Activity, Settings, Subscription and popups, in both languages.
@MainActor
final class A11yActivityTests: XCTestCase {
    private let key = "fh.lang"
    private var saved: String?
    override func setUp() { saved = UserDefaults.standard.string(forKey: key) }
    override func tearDown() { UserDefaults.standard.set(saved, forKey: key) }
    private func lang(_ c: String) { UserDefaults.standard.set(c, forKey: key) }
    private let day = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 8, minute: 5))!
    private let evening = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 21, minute: 30))!

    // Dates and times follow the app language
    func testTimeFormatsPerLanguage() {
        lang("vi"); XCTAssertEqual(FHTime.hm(day), "08:05"); XCTAssertEqual(FHTime.hm(evening), "21:30"); XCTAssertEqual(FHTime.dmy(day), "06/12/2026")
        lang("en"); XCTAssertEqual(FHTime.hm(day), "8:05 AM"); XCTAssertEqual(FHTime.hm(evening), "9:30 PM"); XCTAssertEqual(FHTime.dmy(day), "Dec 6, 2026")
    }
    func testDayLabelPerLanguage() {
        lang("vi"); XCTAssertEqual(FHTime.dayLabel(day, now: day), "Hôm nay")
        lang("en"); XCTAssertEqual(FHTime.dayLabel(day, now: day), "Today")
        let later = Calendar.current.date(byAdding: .day, value: 5, to: day)!
        XCTAssertEqual(FHTime.dayLabel(day, now: later), "Dec 6, 2026")
    }
    func testNumbersInSentencesPerLanguage() {
        lang("vi"); XCTAssertEqual(tr("value_days", 365), "365 ngày")
        lang("en"); XCTAssertEqual(tr("value_days", 365), "365 days")
        XCTAssertEqual(tr("value_days", 1), "1 days", "known limit: no plural rule yet, the sentences avoid a count of 1")
    }

    // Event text
    func testDescribeIsTranslated() {
        let e = ActivityEvent(id: "x", familyId: "f", memberId: "ba", kind: .sosSent, at: day)
        lang("vi"); XCTAssertEqual(describe(e, name: "Bà Lan").title, "Bà Lan cần giúp")
        lang("en"); XCTAssertEqual(describe(e, name: "Bà Lan").title, "Bà Lan needs help"); XCTAssertEqual(describe(e, name: "Bà Lan").detail, "Help request sent at 8:05 AM")
    }

    // One spoken sentence per row
    func testEventRowLabelAndUnreadValue() {
        lang("vi")
        var r = ActivityA11y.eventRow(title: "Bà Lan đã xác nhận", day: "Hôm nay", time: "08:05", unread: true)
        XCTAssertEqual(r.label, "Bà Lan đã xác nhận, Hôm nay 08:05"); XCTAssertEqual(r.value, "chưa đọc")
        lang("en")
        r = ActivityA11y.eventRow(title: "Bà Lan confirmed", day: "Today", time: "8:05 AM", unread: true)
        XCTAssertEqual(r.label, "Bà Lan confirmed, Today 8:05 AM"); XCTAssertEqual(r.value, "unread")
        XCTAssertEqual(ActivityA11y.eventRow(title: "x", day: "y", time: "z", unread: false).value, "", "read rows say nothing extra")
    }
    func testUrgencyIsReadFirstAndCountsAreOneSentence() {
        lang("vi"); XCTAssertEqual(ActivityA11y.urgent(name: "Ông Hải"), "Khẩn cấp: Ông Hải cần giúp")
        lang("en"); XCTAssertEqual(ActivityA11y.urgent(name: "Ông Hải"), "Urgent: Ông Hải needs help")
        XCTAssertEqual(ActivityA11y.counts(confirmed: 3, late: 1), "3 confirmations, 1 overdue")
    }

    // Subscription: plan and limits as a sentence, price spoken
    func testSubscriptionSpokenSummary() {
        let s = SubscriptionStore()
        s.apply(["plan": "free", "status": "active", "max_families": 1, "max_members": 2, "history_days": 30])
        lang("en"); XCTAssertEqual(s.spokenSummary, "Current plan: Free. Members you add: 2, families: 1, history kept: 30 days.")
        lang("vi"); XCTAssertTrue(s.spokenSummary.hasPrefix("Gói hiện tại: Miễn phí."))
        s.apply(["plan": "family_plus", "status": "active", "max_families": 5, "max_members": 20, "history_days": 0])
        lang("en"); XCTAssertTrue(s.spokenSummary.contains("Family Plus")); XCTAssertTrue(s.spokenSummary.contains("Members you add: 20"))
        XCTAssertEqual(SubscriptionStore.spokenProduct(name: "Family Plus Monthly", price: "$1.99"), "Family Plus Monthly, $1.99")
    }
    func testSubscriptionDateFollowsLanguage() {
        lang("en"); XCTAssertEqual(SubscriptionStore.dateText(day), "Dec 6, 2026")
        lang("vi"); XCTAssertTrue(SubscriptionStore.dateText(day).contains("2026"))
        XCTAssertNotEqual(SubscriptionStore.dateText(day), "Dec 6, 2026")
    }

    // Popups, error states, plan text
    func testPopupAndErrorCopyIsTranslated() {
        lang("en")
        XCTAssertEqual(ErrorKind.offline.title, "No connection"); XCTAssertEqual(ErrorKind.offline.action, "Try again")
        XCTAssertEqual(Plan.free.title, "Free")
        lang("vi"); XCTAssertEqual(ErrorKind.offline.title, "Không có kết nối"); XCTAssertEqual(Plan.free.title, "Miễn phí")
    }
    func testErrorTextFromServerFollowsLanguage() {
        lang("en"); XCTAssertEqual(SettingsStore.message(APIError(status: 403, code: "FORBIDDEN")), "You do not have permission to do this.")
        XCTAssertEqual(SrvState.offline.message, "Could not reach the server. Check the network and try again.")
        lang("vi"); XCTAssertEqual(SettingsStore.message(APIError(status: 403, code: "FORBIDDEN")), "Bạn không có quyền thực hiện việc này.")
    }
    func testSosStatusAndRoleLabels() {
        lang("en"); XCTAssertEqual(APISosStatus(state: .active).label, "Sent to your relatives")
        XCTAssertEqual(styleTitle(.senior), "Senior"); XCTAssertEqual(ContactRules.name("a"), "Enter a name (at least 2 characters)")
        lang("vi"); XCTAssertEqual(APISosStatus(state: .active).label, "Đã gửi cho người thân")
    }
    func testLanguageNamesAndAnnouncementUseNewLanguage() {
        lang("en"); XCTAssertEqual(tr("a11y_switched_to_value", AppLanguage.vi.title), "Switched to Tiếng Việt")
        lang("vi"); XCTAssertEqual(tr("a11y_switched_to_value", AppLanguage.en.title), "Đã chuyển sang English")
    }
    func testNotificationTitlesTranslated() {
        lang("en"); XCTAssertEqual(AppNotification(id: "1", category: "emergency_request", familyId: "f", occurrenceId: nil, createdAt: day, readAt: nil).title, "Someone needs help")
    }
}
