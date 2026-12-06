import SwiftUI

// Visual tokens (same as iOS FamilyWidgets.swift). Flat, weights 500/600/700 only. Shared with the widget target.
enum Theme {
    static let primary = Color(red: 0, green: 0.357, blue: 0.333)          // #005B55
    static let success = Color(red: 0.157, green: 0.463, blue: 0.310)      // #28764F
    static let emergency = Color(red: 0.788, green: 0.176, blue: 0.176)    // #C92D2D
    static let warning = Color(red: 0.965, green: 0.784, blue: 0.373)      // #F6C85F (dark text)
    static let ink = Color(red: 0.125, green: 0.169, blue: 0.157)          // #202B28
    // Lighter tones for the dark watch background.
    static let successLight = Color(red: 0.549, green: 0.835, blue: 0.655)   // #8CD5A7
    static let emergencyLight = Color(red: 1, green: 0.706, blue: 0.671)     // #FFB4AB
    static let muted = Color(red: 0.36, green: 0.40, blue: 0.39)
}

extension CheckState {
    var color: Color {
        switch self {
        case .pending, .sending: return Theme.primary
        case .confirmed, .alreadyConfirmed: return Theme.success
        case .queued: return Theme.warning
        case .failed: return Theme.emergency
        case .notDue, .expired: return Theme.muted
        }
    }
    var textColor: Color { self == .queued ? Theme.ink : .white }
    var icon: String {
        switch self {
        case .pending: return "heart.fill"
        case .sending: return "ellipsis"
        case .confirmed, .alreadyConfirmed: return "checkmark"
        case .queued: return "clock.arrow.circlepath"
        case .failed: return "arrow.clockwise"
        case .notDue: return "clock"
        case .expired: return "xmark"
        }
    }
    /// Only a pending or failed request can be tapped; sending/queued/done states cannot.
    var tappable: Bool { self == .pending || self == .failed }
}
