import SwiftUI

/// Spoken text for the Activity screens (one sentence per row). Pure functions so tests can check both languages.
enum ActivityA11y {
    /// Inbox/history row: label = who and what, then day and time; value = "chưa đọc" only when unread.
    static func eventRow(title: String, day: String, time: String, unread: Bool) -> (label: String, value: String) {
        (tr("%@, %@ %@", title, day, time), unread ? tr("unread") : "")
    }
    static func counts(confirmed: Int, late: Int) -> String {
        tr("value_confirmations_value_overdue", confirmed, late)
    }
    static func urgent(name: String) -> String { tr("urgent_value_needs_help", name) }
}
