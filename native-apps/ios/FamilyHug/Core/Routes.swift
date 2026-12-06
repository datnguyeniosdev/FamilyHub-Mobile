import SwiftUI
import Observation

/// Every pushed screen. Tab roots (Home, Routines, Family, History, Settings) are not routes: they are the tabs.
/// Mirrors the GoRouter paths of the Flutter app (see docs/v3-mapping.md).
enum Route: Hashable {
    // Auth (B02-B04) and family setup (C01-C05)
    case login, register, codeLogin, reset
    case setupStart, setupCreate, setupJoin, setupInvite, setupProfile
    // Family / members (D, G)
    case memberStatus(String), pending(String?), familySwitch
    case memberSettings(String), addMember, memberMode(String), memberRole(String), pairMember(String), inviteMember
    // Schedules (H)
    case schedule(String), scheduleEditor(String?)
    // Activity (I, J04, K)
    case inbox, notification(String), overdue, historyEvent(String), memberHistory(String), sosIncoming(String), helperRequest(String)
    // Settings (L) and emergency (J01)
    case language, errorState(String), subscription, profile, profileEdit, accessibility, contacts, modeSettings, notificationSettings, privacy, sosEscalation, sosHelper, transferOwner, emergency
    // One-tap check-in entered from outside (notification, widget, deep link): F01
    case checkIn(String)
    /// DEBUG only (`-fhOpen widgetGallery`): every widget and Live Activity view with sample values.
    case widgetGallery
}

/// One navigation path per tab so switching tabs keeps each tab's history.
@MainActor @Observable
final class Router {
    var path = NavigationPath()
    /// Wide layout, detail pane: the screen currently shown as the pane's own content (not pushed, so no Back button).
    var selected: Route?
    /// Wide layout, master pane: a push does not stack a screen, it replaces the detail pane's content.
    var replaceTarget: Router?
    /// This router drives a detail pane (set by the wide shell).
    var isDetail = false
    func push(_ r: Route) {
        if let t = replaceTarget { t.selected = r; t.path = NavigationPath() }
        else if isDetail, selected == nil { selected = r }      // first screen into an empty detail pane: its content, not a push
        else { path.append(r) }
    }
    func pop() { if !path.isEmpty { path.removeLast() } }
    func popToRoot() { path = NavigationPath() }
}

#if DEBUG
extension Route {
    /// Screenshot hook: `-fhOpen memberStatus:ba` or `-fhOpen login` pushes that screen on launch (debug builds only).
    static func fromArgument(_ a: String) -> Route? {
        let parts = a.split(separator: ":", maxSplits: 1).map(String.init)
        let id = parts.count > 1 ? parts[1] : ""
        switch parts[0] {
        case "login": return .login
        case "register": return .register
        case "codeLogin": return .codeLogin
        case "reset": return .reset
        case "setupStart": return .setupStart
        case "setupCreate": return .setupCreate
        case "setupJoin": return .setupJoin
        case "setupInvite": return .setupInvite
        case "setupProfile": return .setupProfile
        case "familySwitch": return .familySwitch
        case "addMember": return .addMember
        case "inviteMember": return .inviteMember
        case "inbox": return .inbox
        case "overdue": return .overdue
        case "language": return .language
        case "subscription": return .subscription
        case "profile": return .profile
        case "profileEdit": return .profileEdit
        case "accessibility": return .accessibility
        case "contacts": return .contacts
        case "modeSettings": return .modeSettings
        case "notificationSettings": return .notificationSettings
        case "privacy": return .privacy
        case "sosEscalation": return .sosEscalation
        case "sosHelper": return .sosHelper
        case "transferOwner": return .transferOwner
        case "emergency": return .emergency
        case "memberStatus": return .memberStatus(id)
        case "memberSettings": return .memberSettings(id)
        case "memberMode": return .memberMode(id)
        case "memberRole": return .memberRole(id)
        case "pairMember": return .pairMember(id)
        case "schedule": return .schedule(id)
        case "notification": return .notification(id)
        case "historyEvent": return .historyEvent(id)
        case "memberHistory": return .memberHistory(id)
        case "sosIncoming": return .sosIncoming(id)
        case "helperRequest": return .helperRequest(id)
        case "checkIn": return .checkIn(id)
        case "widgetGallery": return .widgetGallery
        case "pending": return .pending(id.isEmpty ? nil : id)
        case "scheduleEditor": return .scheduleEditor(id.isEmpty ? nil : id)
        default: return nil
        }
    }

    static var launchRoute: Route? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-fhOpen"), i + 1 < a.count else { return nil }
        return fromArgument(a[i + 1])
    }
}
#endif
