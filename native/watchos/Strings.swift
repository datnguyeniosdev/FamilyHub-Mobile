import Foundation

// Vietnamese + English, same wording as the phone app. Shared with the widget target.
struct Strings {
    let vi: Bool
    init(lang: String) { vi = lang != "en" }
    private func t(_ v: String, _ e: String) -> String { vi ? v : e }

    var imOK: String { t("Tôi vẫn khỏe", "I'm OK") }
    var needHelp: String { t("Cần giúp", "Need help") }
    var confirmed: String { t("Đã xác nhận", "Confirmed") }
    var waiting: String { t("Chờ kết nối", "Waiting for connection") }
    var tryAgain: String { t("Thử lại", "Try again") }
    var notDue: String { t("Chưa đến giờ", "Not due yet") }
    var noLongerNeeded: String { t("Không còn cần nữa", "No longer needed") }
    var sending: String { t("Đang gửi…", "Sending…") }
    var sent: String { t("Đã gửi", "Sent") }
    var phoneNotReachable: String { t("Không kết nối được điện thoại", "Phone not reachable") }
    var couldNotSend: String { t("Chưa gửi được", "Could not send") }
    var couldNotSendCall: String { t("Chưa gửi được. Hãy gọi trực tiếp.", "Could not send. Call directly.") }
    var openOnPhone: String { t("Mở Family Hug trên iPhone", "Open Family Hug on iPhone") }
    var noRequest: String { t("Chưa có yêu cầu nào", "No check-in right now") }
    var stale: String { t("Dữ liệu cũ", "Out of date") }
    var checkinTitle: String { t("Xác nhận", "Check-in") }
    var family: String { t("Gia đình", "Family") }
    var private_: String { t("Nội dung được ẩn", "Content hidden") }
    func call(_ name: String?) -> String { name.map { t("Gọi \($0)", "Call \($0)") } ?? t("Gọi", "Call") }
    func sentAt(_ time: String) -> String { t("Đã gửi lúc \(time)", "Sent at \(time)") }
    func updatedAt(_ time: String) -> String { t("Cập nhật \(time)", "Updated \(time)") }
    func checkins(_ done: Int, _ total: Int) -> String {
        t("\(done) trên \(total) lượt xác nhận", "\(done) of \(total) check-ins")
    }
    var done: String { t("hoàn thành", "done") }
    var nobodyOverdue: String { t("Không có ai quá hạn", "Nobody overdue") }
    func overdueCount(_ n: Int) -> String { t("\(n) quá hạn", "\(n) overdue") }
    func worst(_ name: String, minutes: Int) -> String { "\(name) · \(duration(minutes))" }
    func duration(_ m: Int) -> String {
        m >= 60 ? (m % 60 == 0 ? t("\(m / 60) giờ", "\(m / 60) h") : t("\(m / 60) giờ \(m % 60)", "\(m / 60) h \(m % 60)"))
                : t("\(m) phút", "\(m) min")
    }
    func barLabel(_ done: Int, _ waiting: Int, _ overdue: Int, _ total: Int) -> String {
        t("\(done) hoàn thành, \(waiting) chờ, \(overdue) quá hạn trên tổng \(total)",
          "\(done) done, \(waiting) waiting, \(overdue) overdue of \(total)")
    }
    func needsAttention(_ n: Int) -> String { t("\(n) cần chú ý", "\(n) need attention") }

    func label(_ s: CheckState, action: String?) -> String {
        switch s {
        case .pending: return action ?? imOK
        case .sending: return sending
        case .confirmed, .alreadyConfirmed: return confirmed
        case .queued: return waiting
        case .failed: return tryAgain
        case .notDue: return notDue
        case .expired: return noLongerNeeded
        }
    }
}
