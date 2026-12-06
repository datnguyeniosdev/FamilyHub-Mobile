import SwiftUI

/// One place that maps a `Route` to its screen.
struct RouteView: View {
    let route: Route
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        switch route {
        case .login: LoginView()
        case .register: RegisterView()
        case .codeLogin: CodeLoginView()
        case .reset: ResetView()
        case .setupStart: SetupStartView()
        case .setupCreate: CreateFamilyView()
        case .setupJoin: JoinFamilyView()
        case .setupInvite: InviteView()
        case .setupProfile: SetupProfileView()
        case .memberStatus(let id): MemberStatusView(id: id)
        case .pending(let f): PendingView(filter: f)
        case .familySwitch: FamilySwitchView()
        case .memberSettings(let id): MemberSettingsView(id: id)
        case .addMember: AddMemberView()
        case .memberMode(let id): MemberModeView(id: id)
        case .memberRole(let id): MemberRoleView(id: id)
        case .pairMember(let id): PairMemberView(id: id)
        case .inviteMember: InviteMemberView()
        case .schedule(let id): ScheduleDetailView(id: id)
        case .scheduleEditor(let id): ScheduleEditorView(id: id)
        case .inbox: InboxView()
        case .notification(let id): NotificationDetailView(id: id)
        case .overdue: OverdueView()
        case .historyEvent(let id): HistoryEventView(id: id)
        case .memberHistory(let id): MemberHistoryView(id: id)
        case .sosIncoming(let id): SosIncomingView(id: id)
        case .helperRequest(let id): HelperRequestView(id: id)
        case .language: LanguageSettingsView()
        case .errorState(let k): ErrorStateView(kind: ErrorKind(rawValue: k) ?? .serverDown)
        case .subscription: SubscriptionView()
        case .profile: ProfileView()
        case .profileEdit: ProfileEditView()
        case .accessibility: AccessibilitySettingsView()
        case .contacts: ContactsView()
        case .modeSettings: ModeSettingsView()
        case .notificationSettings: NotificationSettingsView()
        case .privacy: PrivacyView()
        case .sosEscalation: SosEscalationView()
        case .sosHelper: SosHelperView()
        case .transferOwner: TransferOwnerView()
        case .emergency: EmergencyView()
        case .checkIn(let id): FocusedCheckInView(id: id, repo: env.checkIn)
        case .widgetGallery: WidgetGalleryView()
        }
    }
}
