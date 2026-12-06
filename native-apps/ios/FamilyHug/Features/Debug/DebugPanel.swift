#if DEBUG
import SwiftUI
import Observation

/// Debug builds only. A floating bug button opens a panel to switch role, style and data source, sign in as the mock
/// account, reset the session and jump to any screen. Not compiled into release builds.
@MainActor @Observable
final class DebugNav {
    static let shared = DebugNav()
    var route: Route?
    var tab: Tab?
    var showPanel = false
}

/// Pushes a screen requested from the debug panel onto this stack (only the stack that is on screen).
struct DebugNavModifier: ViewModifier {
    let router: Router
    var active = true
    func body(content: Content) -> some View {
        content.onChange(of: DebugNav.shared.route) { _, r in
            guard active, let r else { return }
            router.push(r)
            DebugNav.shared.route = nil
        }
    }
}
extension View {
    func debugNavigation(_ router: Router, active: Bool = true) -> some View { modifier(DebugNavModifier(router: router, active: active)) }
}

/// Floating button over the whole app.
struct DebugOverlay: ViewModifier {
    @Environment(AppEnvironment.self) private var env
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .leading) {
                // Middle of the left edge: clear of headers, bottom buttons and tab bar.
                Button { DebugNav.shared.showPanel = true } label: {
                    Image(systemName: "ladybug.fill").font(.callout).foregroundStyle(.white)
                        .frame(width: 36, height: 36).background(Color.black.opacity(0.55), in: Circle())
                }
                .padding(.leading, 2)
                .accessibilityLabel("Debug")
            }
            .sheet(isPresented: Binding(get: { DebugNav.shared.showPanel }, set: { DebugNav.shared.showPanel = $0 })) {
                DebugPanel().environment(env).presentationDetents([.medium, .large])
            }
    }
}
extension View { func debugOverlay() -> some View { modifier(DebugOverlay()) } }

struct DebugPanel: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var status = ""
    private let mockPhone = "0907000111", mockPassword = "familyhug1"

    var body: some View {
        NavigationStack {
            List {
                Section("Dữ liệu") {
                    // The app always uses the server. Demo data only with the launch argument -fhDemo (DEBUG).
                    Text(env.live ? "Server thật: \((APIConfig.baseURL?.absoluteString ?? "-"))" : "Dữ liệu mẫu (-fhDemo)").font(.footnote)
                    if !status.isEmpty { Text(status).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Phiên") {
                    Picker("Vai trò", selection: Binding(get: { env.session.role }, set: setRole)) {
                        ForEach(UserRole.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Kiểu giao diện", selection: Binding(get: { env.session.style }, set: { env.session.style = $0 })) {
                        ForEach(UIStyle.allCases) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    Button("Đăng nhập tài khoản mock (\(mockPhone))") { Task { await mockLogin() } }
                    Button("Đăng xuất") { env.session.signOut(); dismiss() }
                    Button("Chưa có gia đình (màn thiết lập)") { env.session.signedIn = true; env.session.hasFamily = false; dismiss() }
                    Button("Đặt lại onboarding và phiên", role: .destructive) { resetAll() }
                }
                Section("Widgets") {
                    Button("Widget gallery") { open(.widgetGallery) }
                    Button("Start Help Live Activity (sample, not sent to the server)") { startSampleHelpActivity() }
                    Button("Start check-in Live Activity (sample)") { Task { await startSampleCheckInActivity() } }
                    Button("End all Live Activities") { Task { await LiveActivityManager.shared.endAll(); status = "Live Activities: \(activityCount)" } }
                    if !status.isEmpty { Text(status).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Tab") {
                    ForEach(Tab.tabs(for: env.session.role)) { t in
                        Button(t.title) { DebugNav.shared.tab = t; dismiss() }
                    }
                }
                ForEach(groups, id: \.title) { g in
                    Section(g.title) {
                        ForEach(g.items, id: \.name) { item in
                            Button(item.name) { open(item.route) }
                        }
                    }
                }
                Section("Popup và màn lỗi") {
                    Button("Popup: đạt giới hạn gói") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { env.popups.show(.planLimit("Gói Miễn phí tối đa 5 thành viên. Bạn đang có 5.")) } }
                    Button("Popup: phiên hết hạn") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { env.popups.show(.sessionExpired) } }
                    Button("Popup: mất mạng") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { env.popups.show(.offline) } }
                    Button("Popup: lỗi máy chủ") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { env.popups.show(.serverError("Máy chủ báo lỗi (INTERNAL). Thử lại sau.")) } }
                    ForEach(ErrorKind.allCases, id: \.self) { k in Button("Màn lỗi: \(k.title)") { open(.errorState(k.rawValue)) } }
                }
                Section { Text("Mở màn cần đúng vai trò và phiên (ví dụ màn quản trị cần vai Chủ nhóm).").font(.footnote).foregroundStyle(.secondary) }
            }
            .navigationTitle("Debug").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { dismiss() } } }
        }
    }

    private var activityCount: String {
        let m = LiveActivityManager.shared
        return "help=\(m.helpActivities.count) checkIn=\(m.checkInActivities.count) enabled=\(m.isEnabled())"
    }
    private func startSampleHelpActivity() {
        let m = LiveActivityManager.shared
        let ok = m.startHelp(requestId: "debug-\(Int(Date().timeIntervalSince1970))", sentAt: Date())
        status = "Help started=\(ok). Activity<HelpRequestAttributes>.activities: \(activityCount)"
        print("LIVEACTIVITY help started=\(ok) \(activityCount)")
    }
    private func startSampleCheckInActivity() async {
        await LiveActivityManager.shared.syncCheckIn(occurrenceId: "oc-debug", question: "Debug check-in", phase: .due(until: nil), ending: false)
        status = "Check-in card: \(activityCount)"
        print("LIVEACTIVITY checkin \(activityCount)")
    }

    private func setRole(_ r: UserRole) {
        env.session.role = r
        env.session.signedIn = true
        env.session.hasFamily = true
    }

    private func open(_ r: Route) {
        // A screen that needs a signed-in app: sign in as the current role first when the session is signed out.
        if !env.session.signedIn, !r.isAuthScreen { env.session.signedIn = true; env.session.hasFamily = true }
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { DebugNav.shared.route = r }
    }

    private func mockLogin() async {
        guard env.live else { status = "Chỉ dùng được ở chế độ server thật."; return }
        env.auth.bind(env)
        let ok = await env.auth.login(mockPhone, mockPassword, session: env.session)
        status = ok ? "Đã đăng nhập tài khoản mock." : (env.auth.error ?? "Đăng nhập lỗi.")
        if ok { dismiss() }
    }

    private func resetAll() {
        UserDefaults.standard.removeObject(forKey: "fh.onboarded")
        KeychainTokenStore().clear()
        env.session.signOut()
        status = "Đã đặt lại. Khởi động lại app để thấy phần giới thiệu."
    }

    // MARK: Screens
    private var sampleMember: String { env.live ? (env.members.all.first?.id ?? "") : "ba" }
    private var sampleSchedule: String { env.schedules.items.first?.id ?? "s1" }
    private typealias Item = (name: String, route: Route)
    private var groups: [(title: String, items: [Item])] {
        [
            ("Đăng nhập", [("Đăng nhập", .login), ("Tạo tài khoản", .register), ("Đăng nhập bằng mã", .codeLogin), ("Quên mật khẩu", .reset)]),
            ("Thiết lập gia đình", [("Bắt đầu", .setupStart), ("Tạo gia đình", .setupCreate), ("Tham gia", .setupJoin), ("Mời", .setupInvite), ("Hồ sơ", .setupProfile)]),
            ("Tổng quan", [("Chi tiết trạng thái", .memberStatus(sampleMember)), ("Quá hạn", .pending("overdue")), ("Chuyển gia đình", .familySwitch)]),
            ("Thành viên", [("Chi tiết", .memberSettings(sampleMember)), ("Thêm", .addMember), ("Kiểu giao diện", .memberMode(sampleMember)),
                            ("Vai trò", .memberRole(sampleMember)), ("Ghép thiết bị", .pairMember(sampleMember)), ("Mời", .inviteMember)]),
            ("Lịch", [("Chi tiết lịch", .schedule(sampleSchedule)), ("Soạn lịch mới", .scheduleEditor(nil)), ("Sửa lịch", .scheduleEditor(sampleSchedule))]),
            ("Hoạt động", [("Thông báo", .inbox), ("Quá hạn", .overdue), ("Sự kiện", .historyEvent("e1")), ("Lịch sử thành viên", .memberHistory(sampleMember)),
                           ("SOS đến", .sosIncoming("e8")), ("Yêu cầu giúp đỡ", .helperRequest("r1"))]),
            ("Cài đặt", [("Gói dịch vụ", .subscription), ("Hồ sơ", .profile), ("Sửa hồ sơ", .profileEdit), ("Trợ năng", .accessibility), ("Liên hệ khẩn cấp", .contacts),
                         ("Kiểu giao diện", .modeSettings), ("Thông báo", .notificationSettings), ("Riêng tư", .privacy), ("Khi không ai trả lời", .sosEscalation),
                         ("Người nhận Cần giúp", .sosHelper), ("Chuyển quyền chủ nhóm", .transferOwner), ("Trợ giúp khẩn cấp", .emergency)]),
            ("Check-in", [("Check-in tập trung", .checkIn("oc-demo"))]),
        ]
    }
}

extension Route {
    var isAuthScreen: Bool {
        switch self { case .login, .register, .codeLogin, .reset: true; default: false }
    }
}
#endif
