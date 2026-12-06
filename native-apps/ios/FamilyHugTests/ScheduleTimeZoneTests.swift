import XCTest
@testable import FamilyHug

final class ScheduleTimeZoneTests: XCTestCase {
    private let hcm = TimeZone(identifier: "Asia/Ho_Chi_Minh")!   // UTC+7, no daylight saving
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!        // UTC+9
    private let week: Set<Int> = [1, 2, 3, 4, 5, 6, 7]

    func testLocalMorningBecomesUTCAndComesBack() {
        let local = ScheduleTimeZone.Slot(minutes: 10 * 60, weekdays: [1, 3])           // 10:00 Mon, Wed in Vietnam
        let utc = ScheduleTimeZone.toUTC(local, from: hcm)
        XCTAssertEqual(utc, .init(minutes: 3 * 60, weekdays: [1, 3]))                   // 03:00 UTC, same days
        XCTAssertEqual(ScheduleTimeZone.fromUTC(utc, to: hcm), local)
    }

    func testEarlyMorningCrossesMidnightAndShiftsDays() {
        let local = ScheduleTimeZone.Slot(minutes: 60, weekdays: [1])                    // 01:00 Monday in Vietnam
        let utc = ScheduleTimeZone.toUTC(local, from: hcm)
        XCTAssertEqual(utc, .init(minutes: 18 * 60, weekdays: [7]))                      // 18:00 Sunday UTC
        XCTAssertEqual(ScheduleTimeZone.fromUTC(utc, to: hcm), local)
    }

    func testLateEveningCrossesForward() {
        let utc = ScheduleTimeZone.Slot(minutes: 20 * 60, weekdays: [7])                 // 20:00 Sunday UTC
        XCTAssertEqual(ScheduleTimeZone.fromUTC(utc, to: hcm), .init(minutes: 3 * 60, weekdays: [1]))   // 03:00 Monday
    }

    func testEveryDayStaysEveryDay() {
        let utc = ScheduleTimeZone.toUTC(.init(minutes: 30, weekdays: week), from: hcm)
        XCTAssertEqual(utc.weekdays, week)
        XCTAssertEqual(utc.minutes, 17 * 60 + 30)
    }

    func testSameInstantReadsDifferentlyInOtherZones() {
        let utc = ScheduleTimeZone.Slot(minutes: 3 * 60, weekdays: [1])
        XCTAssertEqual(ScheduleTimeZone.fromUTC(utc, to: hcm).minutes, 10 * 60)
        XCTAssertEqual(ScheduleTimeZone.fromUTC(utc, to: tokyo).minutes, 12 * 60)
    }

    func testLegacyRoutineSavedInAnotherZoneIsConvertedToTheDeviceZone() {
        let saved = ScheduleTimeZone.Slot(minutes: 8 * 60, weekdays: [2])                // 08:00 Tuesday saved as Tokyo time
        let shown = ScheduleTimeZone.display(saved, savedIn: "Asia/Tokyo", to: hcm)
        XCTAssertEqual(shown, .init(minutes: 6 * 60, weekdays: [2]))                     // 06:00 in Vietnam
        XCTAssertEqual(ScheduleTimeZone.display(saved, savedIn: nil, to: hcm).minutes, 15 * 60)   // no zone = UTC
    }
}
