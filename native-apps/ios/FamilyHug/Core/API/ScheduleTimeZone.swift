import Foundation

/// Schedule times are SAVED IN UTC (timezone "UTC" on the routine) and SHOWN in the device's current time zone.
/// A change of day while converting also shifts the repeat days (1 = Monday ... 7 = Sunday).
/// The offset is taken for `reference` (today), so a zone with daylight saving converts with today's offset.
enum ScheduleTimeZone {
    struct Slot: Equatable { var minutes: Int; var weekdays: Set<Int> }

    /// Local time of `zone` -> UTC.
    static func toUTC(_ s: Slot, from zone: TimeZone = .current, at reference: Date = Date()) -> Slot {
        shift(s, byMinutes: -zone.secondsFromGMT(for: reference) / 60)
    }

    /// UTC -> local time of `zone`.
    static func fromUTC(_ s: Slot, to zone: TimeZone = .current, at reference: Date = Date()) -> Slot {
        shift(s, byMinutes: zone.secondsFromGMT(for: reference) / 60)
    }

    /// A time saved in `source` (any IANA id the server reports, "UTC" when absent) -> the device's zone.
    static func display(_ s: Slot, savedIn source: String?, to zone: TimeZone = .current, at reference: Date = Date()) -> Slot {
        let src = source.flatMap { TimeZone(identifier: $0) } ?? TimeZone(identifier: "UTC")!
        return fromUTC(toUTC(s, from: src, at: reference), to: zone, at: reference)
    }

    private static func shift(_ s: Slot, byMinutes delta: Int) -> Slot {
        let total = s.minutes + delta
        let dayShift = Int((Double(total) / 1440).rounded(.down))      // -1, 0 or 1
        let minutes = total - dayShift * 1440
        let days = Set(s.weekdays.map { (($0 - 1 + dayShift) % 7 + 7) % 7 + 1 })
        return Slot(minutes: minutes, weekdays: days)
    }
}
