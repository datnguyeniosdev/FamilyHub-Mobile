import SwiftUI
import UserNotifications

/// L04 My notification settings. SOS alerts can never be switched off.
struct NotificationSettingsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var granted: Bool?
    @State private var error: String?

    var body: some View {
        @Bindable var st = env.settings
        FHPage(title: tr("notification_settings")) {
            ChoiceCard(title: "Peace of Mind", subtitle: tr("only_alert_when_attention"), symbol: "shield", selected: !st.prefs.confirmations) { Task { error = await st.setConfirmations(false); A11y.announce(error ?? tr("a11y_peace_mind_selected")) } }
            ChoiceCard(title: "Stay Connected", subtitle: tr("also_alert_each_time"), symbol: "heart", selected: st.prefs.confirmations) { Task { error = await st.setConfirmations(true); A11y.announce(error ?? tr("a11y_stay_connected_selected")) } }
            if let error { Text(L(error)).font(.subheadline).foregroundStyle(Brand.emergency) }
            ToggleRow(title: tr("check_in_reminders"), subtitle: tr("alert_when_check_in"), isOn: $st.prefs.reminders).padding(.top, 4)
            ToggleRow(title: tr("overdue_alerts"), subtitle: tr("alert_when_someone_has"), isOn: $st.prefs.overdueAlerts)
            ToggleRow(title: tr("help_sos_alerts"), subtitle: tr("always_on_so_you"), isOn: .constant(true), locked: true)
            ToggleRow(title: tr("sound_and_haptics"), isOn: $st.prefs.sound)
            ToggleRow(title: tr("quiet_hours_22_00"), subtitle: tr("mutes_reminders_and_overdue"), isOn: $st.prefs.quietHours)
            Button {
                Task {
                    let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                    granted = ok
                    A11y.announce(ok ? tr("notifications_on") : tr("permission_not_granted_open"))
                }
            } label: { Label(granted == true ? tr("notifications_on") : tr("turn_on_notifications_on"), systemImage: granted == true ? "checkmark" : "bell") }
                .buttonStyle(SecondaryButtonStyle()).padding(.top, 8)
            if granted == false { Text("permission_not_granted_open").font(.subheadline).foregroundStyle(Brand.emergency) }
        }
        .task {
            if env.live { st.attach(api: env.api); error = await st.loadPrefs() }
        }
    }
}
